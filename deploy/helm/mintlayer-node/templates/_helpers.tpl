{{- define "mln.fullname" -}}
{{- printf "%s-%s" .Release.Name .Chart.Name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "mln.selectorLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "mln.labels" -}}
{{ include "mln.selectorLabels" . }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
mintlayer.io/network: {{ .Values.network }}
{{- end -}}

{{/* image reference: repo@digest when a digest is set, else repo:tag */}}
{{- define "mln.image" -}}
{{- if .digest -}}
{{ .repository }}@{{ .digest }}
{{- else -}}
{{ .repository }}:{{ .tag }}
{{- end -}}
{{- end -}}

{{- define "mln.ports" -}}
{{- $p := index .Values.ports .Values.network -}}
{{- if not $p -}}{{- fail (printf "network must be testnet or mainnet, got %q" .Values.network) -}}{{- end -}}
{{- toYaml $p -}}
{{- end -}}

{{- define "mln.secretName" -}}
{{- default (printf "%s-rpc" (include "mln.fullname" .)) .Values.rpc.existingSecret -}}
{{- end -}}

{{/* ML_TESTNET_NODE_ / ML_MAINNET_NODE_ env prefix used by node-daemon */}}
{{- define "mln.envPrefix" -}}
{{- printf "ML_%s_NODE_" (upper .Values.network) -}}
{{- end -}}
