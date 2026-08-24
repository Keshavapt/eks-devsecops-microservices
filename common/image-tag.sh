#!/bin/bash
# common/image-tag.sh — SINGLE SOURCE OF TRUTH for image tag resolution.
# Sourced by scripts/build-all.sh (local) and mirrored in common/gitlab-ci-build.yml (CI).
#
# Precedence chain (agreed 24-Aug):
#   1. VERSION file            -> "<ver>"            (with CI sha: "<ver>-<sha>")
#   2. Git tag ($CI_COMMIT_TAG)-> "<tag>"            (v-prefix stripped)
#   3. Commit SHA              -> "<sha>"
#   4. Fallback                -> "latest"  (LOCAL CONVENIENCE ONLY — never deploy :latest)
#
# Usage: TAG=$(resolve_tag <service-dir> [git-tag] [commit-sha])

resolve_tag() {
  local dir="$1" ci_tag="${2:-}" sha="${3:-}" ver=""

  # 1. Code-level version
  if [ -s "$dir/VERSION" ]; then
    ver=$(tr -d '[:space:]' < "$dir/VERSION")
    if [ -n "$ver" ]; then
      if [ -n "$sha" ]; then echo "${ver}-${sha}"; else echo "$ver"; fi
      return 0
    fi
  fi

  # 2. Git release tag (strip leading v)
  if [ -n "$ci_tag" ]; then echo "${ci_tag#v}"; return 0; fi

  # 3. Immutable commit SHA
  if [ -n "$sha" ];    then echo "$sha";       return 0; fi

  # 4. Last resort — warn loudly
  echo "latest"
}
