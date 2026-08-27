# =============================================================================
#  _helpers.tpl — reusable templates (Stage 3.7)
# =============================================================================
#  Usage notes (learning):
#    - "define" creates a named snippet; "include" renders it.
#    - Templates receive ONE dot-context. To pass multiple things inside,
#      build a dict and read the root context back via $ (global root).
# =============================================================================

# Full namespace (values override-able):  include "robot-shop.namespace" .
{{- define "robot-shop.namespace" -}}
{{ .Values.namespace | default "robot-shop" }}
{{- end -}}

# Standard pod labels. Call as:
#   include "robot-shop.labels" (dict "root" $ "app" .service.name)
{{- define "robot-shop.labels" -}}
app: {{ .app }}
app.kubernetes.io/name: {{ .app }}
app.kubernetes.io/part-of: robot-shop
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/version: {{ .root.Chart.AppVersion }}
app.kubernetes.io/managed-by: {{ .root.Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .root.Chart.Name .root.Chart.Version }}
{{- end -}}

# Fully-qualified image ref. Call as:
#   include "robot-shop.image" (dict "repo" .Values.images.repository
#                                "name" <svc> "tag" .Values.images.tag)
{{- define "robot-shop.image" -}}
{{ .repo }}/{{ .name }}:{{ .tag }}
{{- end -}}

