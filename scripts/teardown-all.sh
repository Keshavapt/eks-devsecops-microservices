#!/usr/bin/env bash
# =============================================================================
#  scripts/teardown-all.sh — ONE-COMMAND full AWS teardown (bill → ~$0)
# =============================================================================
#  Encodes every lesson from TEARDOWN.md + issues_faced.md:
#    1. Ingress deleted FIRST (else orphaned ALB bills forever — LBC dies w/ cluster)
#    2. eksctl/CF stacks: TerminationProtection disabled before delete (issue #15)
#    3. compute module `prevent_destroy` temporarily stripped for tf destroy (#9-11 era fix)
#    4. Orphan sweep: NAT · EIP · VPCs · EBS · log groups · key pairs · LBs
#  NEVER touches: S3 state bucket (your state!), default VPC, IAM user terraform-dev.
#
#  Usage:
#    scripts/teardown-all.sh --yes            # full teardown, no prompts
#    scripts/teardown-all.sh --dry-run        # audit only: show what WOULD be deleted
#    scripts/teardown-all.sh --yes --with-ecr # also delete the 6 ECR repos (re-pushable)
#    scripts/teardown-all.sh --skip-k8s       # infra-only (cluster already gone)
# =============================================================================
set -euo pipefail

REGION="${AWS_REGION:-us-east-1}"
TF_DIR="$(cd "$(dirname "$0")/../IaaC" && pwd)"
TF_ENV="${TF_ENV:-dev}"                       # environments/${TF_ENV}.backend.hcl
NS="robot-shop"
CLUSTER="EKS_three_tier_architecture"
KEEP_BUCKET="${KEEP_BUCKET:-kpt-devvpc}"      # NEVER deleted
KEEP_IAM_USER="terraform-dev"                 # NEVER deleted
DRY_RUN=no; WITH_ECR=no; SKIP_K8S=no; ASSUME_YES=no

for a in "$@"; do case "$a" in
  --dry-run) DRY_RUN=yes ;; --with-ecr) WITH_ECR=yes ;;
  --skip-k8s) SKIP_K8S=yes ;; --yes) ASSUME_YES=yes ;;
  *) echo "unknown flag: $a"; exit 1 ;;
esac; done

c_g=$'\033[32m'; c_y=$'\033[33m'; c_r=$'\033[31m'; c_0=$'\033[0m'
say()  { echo "${c_g}==>${c_0} $*"; }
warn() { echo "${c_y}WARN:${c_0} $*"; }
die()  { echo "${c_r}ERROR:${c_0} $*"; exit 1; }
# run <desc> <cmd...>  — executes unless --dry-run
run()  { local d="$1"; shift; if [ "$DRY_RUN" = yes ]; then echo "  [dry-run] $d"; else "$@"; fi; }

# ── 0 · preflight ────────────────────────────────────────────────────────────
command -v aws >/dev/null      || die "aws CLI not found"
command -v terraform >/dev/null || die "terraform not found"
aws sts get-caller-identity --region "$REGION" >/dev/null 2>&1 || die "AWS creds invalid (aws sts failed)"
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
echo "Account: $ACCOUNT · Region: $REGION · Mode: $([ $DRY_RUN = yes ] && echo DRY-RUN || echo DESTROY)"
[ $ASSUME_YES = yes ] || [ $DRY_RUN = yes ] || read -rp "This DESTROYS billable resources. Continue? (type yes): " a
[ $ASSUME_YES = yes ] || [ $DRY_RUN = yes ] || [ "$a" = "yes" ] || die "aborted"

# ── 1 · K8s layer: Ingress FIRST, then workloads ────────────────────────────
if [ $SKIP_K8S = no ]; then
  say "1 · K8s: delete Ingress → helm release → namespace"
  if kubectl --kubeconfig "$HOME/.kube/config-aws" get ns "$NS" >/dev/null 2>&1; then
    K="kubectl --kubeconfig $HOME/.kube/config-aws"
    run "delete all Ingresses (kills ALB via LBC)" $K delete ingress -n "$NS" --all --ignore-not-found
    run "uninstall helm release" helm uninstall robot-shop -n "$NS" || true
    run "delete namespace" $K delete ns "$NS" --ignore-not-found --timeout=180s || warn "namespace still terminating (pods draining)"
  else
    warn "cannot reach cluster/ns — skipping k8s step (already gone?)"
  fi
  # wait until no LBs remain (LBC deletes them async ~1-3 min)
  n=1; while : ; do
    LBS=$(aws elbv2 describe-load-balancers --region "$REGION" --query 'length(LoadBalancers)' --output text 2>/dev/null || echo 0)
    [ "$LBS" = "0" ] && break
    [ $n -ge 18 ] && { warn "$LBS load balancer(s) STILL present after 3 min — manual check needed"; break; }
    echo "  waiting for LB deletion ($LBS left)..."; sleep 10; n=$((n+1))
  done
fi

# ── 2 · sweep any load balancers Terraform never knew about ─────────────────
say "2 · LB sweep (orphans)"
for arn in $(aws elbv2 describe-load-balancers --region "$REGION" --query 'LoadBalancers[].LoadBalancerArn' --output text 2>/dev/null); do
  warn "deleting orphan LB: $arn"
  run "delete LB listeners+LB" bash -c "aws elbv2 describe-listeners --load-balancer-arn '$arn' --region $REGION --query 'Listeners[].ListenerArn' --output text | tr '\t' '\n' | xargs -r -n1 aws elbv2 delete-listener --listener-arn --region $REGION; aws elbv2 delete-load-balancer --load-balancer-arn '$arn' --region $Region 2>/dev/null || aws elbv2 delete-load-balancer --load-balancer-arn '$arn' --region $REGION"
done

# ── 3 · terraform destroy (with prevent_destroy shim) ───────────────────────
say "3 · terraform destroy"
cd "$TF_DIR"
STATE_COUNT=$(terraform state list 2>/dev/null | wc -l | tr -d ' ')
if [ "$STATE_COUNT" = "0" ]; then
  warn "terraform state is empty — nothing to destroy via TF"
else
  # shim: temporarily comment prevent_destroy (compute module protects the runner)
  SHIMMED=""
  for f in modules/*/main.tf modules/*/*.tf; do
    [ -f "$f" ] || continue
    if grep -q 'prevent_destroy' "$f"; then
      cp "$f" "$f.teardown-bak"; sed -i '' 's|^\(\s*prevent_destroy\)|#\1|' "$f" 2>/dev/null \
        || sed -i 's|^\(\s*prevent_destroy\)|#\1|' "$f"
      SHIMMED="$SHIMMED $f"; warn "temporarily disabled prevent_destroy in $f"
    fi
  done
  restore_shim() { for f in $SHIMMED; do [ -f "$f.teardown-bak" ] && mv "$f.teardown-bak" "$f" && echo "restored $f"; done; }
  trap restore_shim EXIT

  terraform init -input=false -backend-config="environments/$TF_ENV.backend.hcl" >/dev/null
  if [ $DRY_RUN = yes ]; then
    terraform plan -destroy -var-file=terraform.tfvars -backend-config="environments/$TF_ENV.backend.hcl" | tail -5
  else
    terraform destroy -auto-approve -var-file=terraform.tfvars \
      -backend-config="environments/$TF_ENV.backend.hcl" | tail -8
  fi
  restore_shim; trap - EXIT
fi
cd - >/dev/null

# ── 4 · orphan sweep — everything Terraform does NOT track ──────────────────
say "4 · orphan sweep"

# 4a · NAT gateways ($33/mo each — issue #15: eksctl leftovers)
NATS=$(aws ec2 describe-nat-gateways --region "$REGION" --filter Name=state,Values=available,pending --query 'NatGateways[].NatGatewayId' --output text 2>/dev/null)
for nat in $NATS; do warn "deleting NAT: $nat"; run "delete NAT" aws ec2 delete-nat-gateway --nat-gateway-id "$nat" --region "$REGION"; done
if [ -n "$NATS" ] && [ $DRY_RUN = no ]; then
  say "   waiting for NAT deletion (releases the EIP binding)..."; sleep 60
fi

# 4b · Elastic IPs (bill when unattached)
for alloc in $(aws ec2 describe-addresses --region "$REGION" --query 'Addresses[].AllocationId' --output text 2>/dev/null); do
  warn "releasing EIP: $alloc"; run "release EIP" aws ec2 release-address --allocation-id "$alloc" --region "$REGION" || true
done

# 4c · CloudFormation stacks (eksctl leftovers — issue #15: TerminationProtection)
#     NOTE: skip stacks already DELETE_COMPLETE *or* DELETE_IN_PROGRESS (else we'd
#     re-delete an in-flight stack — caught during dry-run testing 27-Aug)
for stack in $(aws cloudformation list-stacks --region "$REGION" \
    --query "StackSummaries[?StackStatus!='DELETE_COMPLETE' && StackStatus!='DELETE_IN_PROGRESS' && contains(StackName, 'eksctl')].StackName" --output text 2>/dev/null); do
  name="$stack"; warn "deleting CF stack: $name"
  run "disable TerminationProtection" aws cloudformation update-termination-protection \
      --no-enable-termination-protection --stack-name "$name" --region "$REGION"
  run "delete stack" aws cloudformation delete-stack --stack-name "$name" --region "$REGION"
done

# 4d · non-default VPCs — dependency order (free, but hygiene; skews audits)
for vpc in $(aws ec2 describe-vpcs --region "$REGION" --filters Name=is-default,Values=false --query 'Vpcs[].VpcId' --output text 2>/dev/null); do
  warn "tearing down VPC: $vpc"
  for s in $(aws ec2 describe-subnets --region "$REGION" --filters Name=vpc-id,Values="$vpc" --query 'Subnets[].SubnetId' --output text); do
    run "delete subnet" aws ec2 delete-subnet --subnet-id "$s" --region "$REGION" || true
  done
  for rt in $(aws ec2 describe-route-tables --region "$REGION" --filters Name=vpc-id,Values="$vpc" --query 'RouteTables[?Associations[0].Main!=`true`].RouteTableId' --output text); do
    run "delete route table" aws ec2 delete-route-table --route-table-id "$rt" --region "$REGION" || true
  done
  for sg in $(aws ec2 describe-security-groups --region "$REGION" --filters Name=vpc-id,Values="$vpc" --query 'SecurityGroups[?GroupName!=`default`].GroupId' --output text); do
    run "delete SG" aws ec2 delete-security-group --group-id "$sg" --region "$REGION" || true
  done
  for igw in $(aws ec2 describe-internet-gateways --region "$REGION" --filters Name=attachment.vpc-id,Values="$vpc" --query 'InternetGateways[].InternetGatewayId' --output text); do
    run "detach+delete IGW" bash -c "aws ec2 detach-internet-gateway --internet-gateway-id '$igw' --vpc-id '$vpc' --region $REGION && aws ec2 delete-internet-gateway --internet-gateway-id '$igw' --region $REGION" || true
  done
  run "delete VPC" aws ec2 delete-vpc --vpc-id "$vpc" --region "$REGION" || warn "VPC $vpc delete deferred (async deps) — re-run script in 5 min"
done


# 4e · unattached EBS volumes
for vol in $(aws ec2 describe-volumes --region "$REGION" --filters Name=status,Values=available --query 'Volumes[].VolumeId' --output text 2>/dev/null); do
  warn "deleting volume: $vol"; run "delete volume" aws ec2 delete-volume --volume-id "$vol" --region "$REGION" || true
done

# 4f · CloudWatch log groups (silent penny-drains)
for lg in $(aws logs describe-log-groups --region "$REGION" --log-group-name-prefix /aws/ --query 'logGroups[].logGroupName' --output text 2>/dev/null | tr '\t' '\n'); do
  warn "deleting log group: $lg"; run "delete log group" aws logs delete-log-group --log-group-name "$lg" --region "$REGION" || true
done

# 4g · key pairs
for kp in $(aws ec2 describe-key-pairs --region "$REGION" --query 'KeyPairs[].KeyName' --output text 2>/dev/null); do
  warn "deleting key pair: $kp"; run "delete key pair" aws ec2 delete-key-pair --key-name "$kp" --region "$REGION" || true
done

# 4h · ECR (OPT-IN — images are re-pushable but take a build)
if [ $WITH_ECR = yes ]; then
  for r in $(aws ecr describe-repositories --region "$REGION" --query "repositories[?starts_with(repositoryName, \`robot-shop/\`)].repositoryName" --output text 2>/dev/null); do
    warn "deleting ECR repo: $r"; run "delete repo" aws ecr delete-repository --repository-name "$r" --force --region "$REGION" || true
  done
else
  say "ECR repos KEPT (use --with-ecr to delete) — storage is pennies"
fi

# ── 5 · NEVER deleted (on purpose) ──────────────────────────────────────────
say "5 · intentionally kept:"
echo "    · S3 state bucket: s3://$KEEP_BUCKET   (your terraform state — DO NOT DELETE)"
echo "    · IAM user:        $KEEP_IAM_USER      (free; needed for rebuild)"
[ $WITH_ECR = no ] && echo "    · ECR robot-shop/* images (pennies; --with-ecr removes)"

# ── 6 · final audit — anything still billing? ───────────────────────────────
say "6 · final audit"
chk() { local label="$1"; shift; local n; n=$("$@" 2>/dev/null | tr -d ' \t'); [ -z "$n" ] && n=0
  if [ "$n" = "0" ]; then echo "  ✅ $label: 0"; else echo "  ❌ $label: $n (re-run this script / check console)"; fi; }
chk "running EC2"        aws ec2 describe-instances --region "$REGION" --filters Name=instance-state-name,Values=running --query 'length(Reservations)' --output text
chk "NAT gateways"       aws ec2 describe-nat-gateways --region "$REGION" --filter Name=state,Values=available,pending --query 'length(NatGateways)' --output text
chk "Elastic IPs"        aws ec2 describe-addresses --region "$REGION" --query 'length(Addresses)' --output text
chk "load balancers"     aws elbv2 describe-load-balancers --region "$REGION" --query 'length(LoadBalancers)' --output text
chk "EKS clusters"       aws eks list-clusters --region "$REGION" --query 'length(clusters)' --output text
chk "non-default VPCs"   aws ec2 describe-vpcs --region "$REGION" --filters Name=is-default,Values=false --query 'length(Vpcs)' --output text
chk "RDS instances"      aws rds describe-db-instances --region "$REGION" --query 'length(DBInstances)' --output text
chk "EKS log groups"     aws logs describe-log-groups --region "$REGION" --log-group-name-prefix /aws/eks --query 'length(logGroups)' --output text
chk "CF stacks (live)"   aws cloudformation list-stacks --region "$REGION" --query "length(StackSummaries[?StackStatus!='DELETE_COMPLETE'])" --output text
echo
say "DONE. Remaining monthly cost ≈ \$0 (S3 state + ECR images are pennies)."
[ $DRY_RUN = yes ] && echo "(dry-run: nothing was actually deleted)"

