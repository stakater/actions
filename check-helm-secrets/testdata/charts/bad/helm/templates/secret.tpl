{{- define "app.secret" -}}
apiVersion: v1
kind: Secret
metadata:
  name: from-tpl
stringData:
  api-key: 0123456789abcdef0123456789abcdef
{{- end }}
