{{- define "api.selectorLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "api.labels" -}}
{{ include "api.selectorLabels" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
{{- end -}}

{{/* Mintlayer's images start as root; we run the program directly as 10001. */}}
{{- define "api.podSecurity" -}}
runAsNonRoot: true
runAsUser: 10001
runAsGroup: 10001
seccompProfile: { type: RuntimeDefault }
{{- end -}}

{{- define "api.containerSecurity" -}}
allowPrivilegeEscalation: false
readOnlyRootFilesystem: true
capabilities: { drop: [ALL] }
{{- end -}}

{{/* Database and node settings; the scanner and the API differ only in prefix. */}}
{{- define "api.env" -}}
{{- $p := .prefix -}}
{{- with .root -}}
- { name: {{ $p }}_NETWORK, value: {{ .Values.network | quote }} }
- { name: {{ $p }}_POSTGRES_HOST, value: {{ .Release.Name }}-postgres }
- { name: {{ $p }}_POSTGRES_USER, value: mintlayer }
- { name: {{ $p }}_POSTGRES_DATABASE, value: mintlayer }
- name: {{ $p }}_POSTGRES_PASSWORD
  valueFrom: { secretKeyRef: { name: {{ .Release.Name }}-postgres, key: password } }
- { name: {{ $p }}_NODE_RPC_ADDRESS, value: "{{ .Values.node.host }}:{{ .Values.node.port }}" }
- name: {{ $p }}_NODE_RPC_USERNAME
  valueFrom: { secretKeyRef: { name: {{ .Values.node.secret }}, key: username } }
- name: {{ $p }}_NODE_RPC_PASSWORD
  valueFrom: { secretKeyRef: { name: {{ .Values.node.secret }}, key: password } }
{{- end -}}
{{- end -}}
