{{/*
Expand the name of the chart.
*/}}
{{- define "onlinestore.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "onlinestore.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "onlinestore.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "onlinestore.labels" -}}
helm.sh/chart: {{ include "onlinestore.chart" . }}
{{ include "onlinestore.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "onlinestore.selectorLabels" -}}
app.kubernetes.io/name: {{ include "onlinestore.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "onlinestore.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "onlinestore.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Common service labels
*/}}
{{- define "onlinestore.serviceLabels" -}}
{{ include "onlinestore.labels" . }}
{{- with .Values.commonLabels }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
Image repository helper
*/}}
{{- define "onlinestore.imageRepository" -}}
{{- if .Values.global.imageRegistry }}
{{- printf "%s/%s" .Values.global.imageRegistry .repository }}
{{- else if .Values.image.registry }}
{{- printf "%s/%s" .Values.image.registry .repository }}
{{- else }}
{{- .repository }}
{{- end }}
{{- end }}

{{/*
Database connection string helper
*/}}
{{- define "onlinestore.databaseConnectionString" -}}
{{- $host := .context.Values.database.postgres.host -}}
{{- $port := .context.Values.database.postgres.port | toString -}}
{{- $user := .context.Values.database.postgres.user -}}
{{- $password := .context.Values.database.postgres.password -}}
{{- $database := .database -}}
{{- printf "Host=%s;Port=%s;Database=%s;Username=%s;Password=%s" $host $port $database $user $password | b64enc }}
{{- end }}

{{/*
Redis connection string helper
*/}}
{{- define "onlinestore.redisConnectionString" -}}
{{- $host := .Values.appRedis.host -}}
{{- $port := .Values.appRedis.port | toString -}}
{{- $password := .Values.appRedis.password -}}
{{- $ssl := .Values.appRedis.ssl -}}
{{- printf "%s:%s,ssl=%t,password=%s,defaultDatabase=0" $host $port $ssl $password | b64enc }}
{{- end }}
