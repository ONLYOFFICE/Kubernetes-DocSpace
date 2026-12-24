{{/*
Check the Installation type
*/}}
{{- define "docspace.installation.type" -}}
{{- $installationType := .Values.global.installationType -}}
{{- $possibleInstallationTypes := list "DEVELOPER" "ENTERPRISE" -}}
{{- if has $installationType $possibleInstallationTypes }}
    {{- $installationType -}}
{{- else -}}
    {{- fail "You have specified an unsupported Installation type! Possible values: DEVELOPER or ENTERPRISE" -}}
{{- end -}}
{{- end -}}

{{/*
Get the ONLYOFFICE Apps Namespace
*/}}
{{- define "docspace.namespace" -}}
{{- if .Values.namespaceOverride -}}
    {{- .Values.namespaceOverride -}}
{{- else -}}
    {{- .Release.Namespace -}}
{{- end -}}
{{- end -}}

{{/*
Get the ONLYOFFICE Apps labels
*/}}
{{- define "docspace.labels.commonLabels" -}}
{{- range $key, $value := .Values.commonLabels }}
{{ $key }}: {{ tpl $value $ }}
{{- end }}
{{- end -}}

{{/*
Get the ONLYOFFICE Apps annotations
*/}}
{{- define "docspace.annotations" -}}
{{- $annotations := toYaml .keyName }}
{{- if contains "{{" $annotations }}
    {{- tpl $annotations .context }}
{{- else }}
    {{- $annotations }}
{{- end }}
{{- end -}}

{{/*
Get the update strategy type for ONLYOFFICE Apps
*/}}
{{- define "docspace.update.strategyType" -}}
{{- if eq .type "RollingUpdate" -}}
    {{- toYaml . | nindent 4 -}}
{{- else -}}
    {{- omit . "rollingUpdate" | toYaml | nindent 4 -}}
{{- end -}}
{{- end -}}

{{/*
Get the ONLYOFFICE Apps Service Account name
*/}}
{{- define "docspace.serviceAccountName" -}}
{{- if .Values.serviceAccount.create -}}
    {{ default .Release.Name .Values.serviceAccount.name }}
{{- else -}}
    {{ default "default" .Values.serviceAccount.name }}
{{- end -}}
{{- end -}}

{{/*
Get the ONLYOFFICE Apps Security Context
*/}}
{{- define "docspace.securityContext" -}}
{{- if not .seLinuxOptions -}}
    {{- omit . "enabled" "seLinuxOptions" | toYaml }}
{{- else -}}
    {{- omit . "enabled" | toYaml }}
{{- end -}}
{{- end -}}

{{/*
A function to return correct registry.
*/}}
{{- define "docspace.imageRegistry" -}}
{{- $context := index . 0 -}}
{{- $registry := coalesce (index . 1) $context.Values.images.registry -}}
{{- if $registry }}
    {{- printf "%s/" ($registry | trimSuffix "/") -}}
{{- end -}}
{{- end -}}

{{/*
Get the ONLYOFFICE Apps image repository
*/}}
{{- define "docspace.imageRepository" -}}
{{- $context := index . 0 -}}
{{- $repo := index . 1 -}}
{{- $repoPrefix := $context.Values.images.repoPrefix -}}
{{- $repoProductName := $context.Values.product.name -}}
{{- if and $repoPrefix (eq $repoPrefix "4testing" ) (contains (printf "%s/" $repoProductName) $repo) -}}
    {{- $repo | replace (printf "%s/" $repoProductName) (printf "%s/%s-" $repoProductName $repoPrefix) -}}
{{- else if $repoPrefix }}
    {{- $repo | replace (printf "%s/" $repoProductName) (printf "%s/" $repoPrefix) -}}
{{- else -}}
    {{- $repo -}}
{{- end -}}
{{- end -}}

{{/*
Get the MySQL password secret
*/}}
{{- define "docspace.mysql.secretName" -}}
{{- if .Values.connections.mysqlPassword -}}
    {{- printf "%s-mysql" .Release.Name -}}
{{- else if .Values.connections.mysqlExistingSecret -}}
    {{- printf "%s" (tpl .Values.connections.mysqlExistingSecret $) -}}
{{- end -}}
{{- end -}}

{{/*
Return true if a secret object should be created for MySQL
*/}}
{{- define "docspace.mysql.createSecret" -}}
{{- if or .Values.connections.mysqlPassword (not .Values.connections.mysqlExistingSecret) -}}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Return MySQL password
*/}}
{{- define "docspace.mysql.password" -}}
{{- if not (empty .Values.connections.mysqlPassword) }}
    {{- .Values.connections.mysqlPassword }}
{{- else -}}
    {{- required "A MySQL Password is required!" .Values.connections.mysqlPassword }}
{{- end }}
{{- end -}}

{{/*
Get the Redis password secret
*/}}
{{- define "docspace.redis.secretName" -}}
{{- if or .Values.connections.redisPassword .Values.connections.redisNoPass -}}
    {{- printf "%s-redis" .Release.Name -}}
{{- else if .Values.connections.redisExistingSecret -}}
    {{- printf "%s" (tpl .Values.connections.redisExistingSecret $) -}}
{{- end -}}
{{- end -}}

{{/*
Return true if a secret object should be created for Redis
*/}}
{{- define "docspace.redis.createSecret" -}}
{{- if or .Values.connections.redisPassword .Values.connections.redisNoPass (not .Values.connections.redisExistingSecret) -}}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Return Redis password
*/}}
{{- define "docspace.redis.password" -}}
{{- if not (empty .Values.connections.redisPassword) }}
    {{- .Values.connections.redisPassword }}
{{- else if .Values.connections.redisNoPass }}
    {{- printf "" }}
{{- else }}
    {{- required "A Redis Password is required!" .Values.connections.redisPassword }}
{{- end }}
{{- end -}}

{{/*
Get the Broker password secret
*/}}
{{- define "docspace.broker.secretName" -}}
{{- if .Values.connections.brokerPassword -}}
    {{- printf "%s-broker" .Release.Name -}}
{{- else if .Values.connections.brokerExistingSecret -}}
    {{- printf "%s" (tpl .Values.connections.brokerExistingSecret $) -}}
{{- end -}}
{{- end -}}

{{/*
Return true if a secret object should be created for Broker
*/}}
{{- define "docspace.broker.createSecret" -}}
{{- if or .Values.connections.brokerPassword (not .Values.connections.brokerExistingSecret) -}}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Return Broker password
*/}}
{{- define "docspace.broker.password" -}}
{{- if not (empty .Values.connections.brokerPassword) }}
    {{- .Values.connections.brokerPassword }}
{{- else }}
    {{- required "A Broker Password is required!" .Values.connections.brokerPassword }}
{{- end }}
{{- end -}}

{{/*
Get the Broker URI
*/}}
{{- define "docspace.broker.uri" -}}
{{- $brokerSecret := include "docspace.broker.secretName" . }}
{{- $secretKey := (lookup "v1" "Secret" .Release.Namespace $brokerSecret).data }}
{{- $keyValue := (get $secretKey .Values.connections.brokerSecretKeyName) | b64dec }}
{{- if .Values.connections.brokerUri -}}
    {{- printf "%s" .Values.connections.brokerUri -}}
{{- else if $keyValue -}}
    {{- printf "%s://%s:%s@%s:%s%s" .Values.connections.brokerProto .Values.connections.brokerUser $keyValue .Values.connections.brokerHost .Values.connections.brokerPort .Values.connections.brokerVhost -}}
{{- else if .Values.connections.brokerPassword -}}
    {{- printf "%s://%s:%s@%s:%s%s" .Values.connections.brokerProto .Values.connections.brokerUser .Values.connections.brokerPassword .Values.connections.brokerHost .Values.connections.brokerPort .Values.connections.brokerVhost -}}
{{- else if not .Values.connections.brokerPassword -}}
    {{- required "A Broker user Password is required!" .Values.connections.brokerPassword -}}
{{- end -}}
{{- end -}}

{{/*
Get the ONLYOFFICE Apps Url Portal
*/}}
{{- define "docspace.url.portal" -}}
{{- if empty .Values.connections.appUrlPortal -}}
    {{- printf "" -}}
{{- else if and .Values.connections.documentServerUrlExternal .Values.router.service.existing -}}
    {{- printf "%s" (tpl .Values.connections.appUrlPortal $) -}}
{{- else if and .Values.router.service.existing (not .Values.connections.documentServerUrlExternal) -}}
    {{- printf "http://%s:%s" (tpl .Values.router.service.existing $) (toString .Values.router.service.port.external) -}}
{{- else if not (empty .Values.connections.appUrlPortal) -}}
    {{- printf "%s" (tpl .Values.connections.appUrlPortal $) -}}
{{- else -}}
    {{- printf "http://router:%s" (toString .Values.router.service.port.external) -}}
{{- end -}}
{{- end -}}

{{/*
Get the jwt secret name
*/}}
{{- define "docspace.jwt.secretName" -}}
{{- if .Values.jwt.existingSecret -}}
    {{- printf "%s" (tpl .Values.jwt.existingSecret $) -}}
{{- else }}
    {{- printf "docspace-jwt" -}}
{{- end -}}
{{- end -}}

{{/*
Return true if a secret object should be created for jwt
*/}}
{{- define "docspace.jwt.createSecret" -}}
{{- if empty .Values.jwt.existingSecret }}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Get a secret name containing Core Machine Key
*/}}
{{- define "docspace.coreMachineKey.secretName" -}}
{{- if .Values.connections.appCoreMachinekey.existingSecret -}}
    {{- printf "%s" (tpl .Values.connections.appCoreMachinekey.existingSecret $) -}}
{{- else }}
    {{- printf "%s-core-machine-key" .Release.Name -}}
{{- end -}}
{{- end -}}

{{/*
Return true if a secret object should be created for Core Machine Key
*/}}
{{- define "docspace.coreMachineKey.createSecret" -}}
{{- if empty .Values.connections.appCoreMachinekey.existingSecret }}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Return Core Machine Key
*/}}
{{- define "docspace.secret.coreMachineKey" -}}
{{- if not (empty .Values.connections.appCoreMachinekey.secretKey) }}
    {{- .Values.connections.appCoreMachinekey.secretKey }}
{{- else }}
    {{- required "A Core Machine Key is required!" .Values.connections.appCoreMachinekey.secretKey }}
{{- end }}
{{- end -}}

{{/*
Return resolver for ONLYOFFICE Apps Router
*/}}
{{- define "docspace.router.resolver" -}}
{{- if .Values.router.resolver.dns -}}
    {{- .Values.router.resolver.dns -}}
{{- else -}}
    {{- printf "local=%s" (toString .Values.router.resolver.local) -}}
{{- end -}}
{{- end -}}

{{/*
Return true if a service object should be created for ONLYOFFICE Apps Router
*/}}
{{- define "docspace.svc.router.create" -}}
{{- if empty .Values.router.service.existing }}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Get the service name for ONLYOFFICE Apps Router
*/}}
{{- define "docspace.svc.router.name" -}}
{{- if .Values.router.service.existing -}}
    {{- printf "%s" (tpl .Values.router.service.existing $) -}}
{{- else -}}
    {{- printf "router" -}}
{{- end -}}
{{- end -}}

{{/*
Get the name of the OpenShift Route for ONLYOFFICE Apps
*/}}
{{- define "docspace.route.name" -}}
{{- if .Values.openshift.route.name -}}
    {{- printf "%s" (tpl .Values.openshift.route.name $) -}}
{{- else -}}
    {{- printf "docspace" -}}
{{- end -}}
{{- end -}}

{{/*
Get the name of the Secret with the certificate for the OpenShift Route
Empty if the Route uses the default certificate of the OpenShift ingress controller
*/}}
{{- define "docspace.route.tls.secretName" -}}
{{- if and .Values.openshift.route.tls.enabled .Values.openshift.route.tls.existingSecret -}}
    {{- printf "%s" (tpl .Values.openshift.route.tls.existingSecret $) -}}
{{- end -}}
{{- end -}}

{{/*
Return true if a service object should be created for ONLYOFFICE Apps Proxy Frontend
*/}}
{{- define "docspace.svc.proxyFrontend.create" -}}
{{- if empty .Values.proxyFrontend.service.existing }}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Get the service name for ONLYOFFICE Apps Proxy Frontend
*/}}
{{- define "docspace.svc.proxyFrontend.name" -}}
{{- if .Values.proxyFrontend.service.existing -}}
    {{- printf "%s" (tpl .Values.proxyFrontend.service.existing $) -}}
{{- else -}}
    {{- printf "proxy-frontend" -}}
{{- end -}}
{{- end -}}

{{/*
Get the PVC name for ONLYOFFICE Apps Data
*/}}
{{- define "docspace.pvc.data.name" -}}
{{- if .Values.persistence.docspaceData.existingClaim -}}
    {{- printf "%s" (tpl .Values.persistence.docspaceData.existingClaim $) -}}
{{- else }}
    {{- printf "docspace-data" -}}
{{- end -}}
{{- end -}}

{{/*
Return true if a pvc object should be created for ONLYOFFICE Apps Data
*/}}
{{- define "docspace.pvc.data.create" -}}
{{- if empty .Values.persistence.docspaceData.existingClaim }}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Get the PVC name for ONLYOFFICE Apps Router log
*/}}
{{- define "docspace.pvc.router.name" -}}
{{- if .Values.persistence.routerLog.existingClaim -}}
    {{- printf "%s" (tpl .Values.persistence.routerLog.existingClaim $) -}}
{{- else }}
    {{- printf "router-log" -}}
{{- end -}}
{{- end -}}

{{/*
Return true if a pvc object should be created for ONLYOFFICE Apps Router log
*/}}
{{- define "docspace.pvc.router.create" -}}
{{- if empty .Values.persistence.routerLog.existingClaim }}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Return true if a secret object should be created for Identity
*/}}
{{- define "docspace.identity.createSecret" -}}
{{- if empty .Values.identity.secret.existingSecret }}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Get a secret name containing Spring encryption secret
*/}}
{{- define "docspace.identity.secretName" -}}
  {{- if .Values.identity.secret.existingSecret -}}
    {{- printf "%s" (tpl .Values.identity.secret.existingSecret $) -}}
  {{- else -}}
    {{- "docspace-identity" -}}
  {{- end -}}
{{- end -}}

{{/*
Generate a random 512-bit secret if the secret does not already exist
*/}}
{{- define "docspace.generateSecret" -}}
{{- $context := index . 0 -}}
{{- $existValue := index . 1 -}}
{{- $getSecretName := index . 2 -}}
{{- $getSecretKey := index . 3 -}}
{{- if not $existValue }}
    {{- $secret_lookup := (lookup "v1" "Secret" $context.Release.Namespace $getSecretName).data }}
    {{- $getSecretValue := (get $secret_lookup $getSecretKey) | b64dec }}
    {{- if $getSecretValue -}}
        {{- printf "%s" $getSecretValue -}}
    {{- else -}}
        {{- printf "%s" (randAlphaNum 64) -}}
    {{- end -}}
{{- else -}}
    {{- printf "%s" $existValue -}}
{{- end -}}
{{- end -}}

{{/*
Determine what value to pass to generateSecret for SPRING_APPLICATION_ENCRYPTION_SECRET
*/}}
{{- define "docspace.identity.springEncryptionValue" -}}
{{- $val := .Values.identity.secret.springEncryptionValue }}
{{- if and $val (ne $val "") }}
  {{- $val }}
{{- else if eq (.Values.identity.secret.generate | toString) "true" }}
  {{- "" }}
{{- else }}
  {{- "secret" }}
{{- end }}
{{- end }}

{{/*
Defines the APP_CORE_SERVER_ROOT value for single-portal setups
*/}}
{{- define "docspace.singlePortalDomain.appCoreServerRoot" -}}
{{- if .Values.ingress.tls.enabled }}
https://*/
{{- else if .Values.singlePortalDomain.job.env.appCoreServerRoot }}
{{ .Values.singlePortalDomain.job.env.appCoreServerRoot }}
{{- else }}
{{ "" }}
{{- end }}
{{- end }}

{{/*
Get the domain for single-portal setups
*/}}
{{- define "docspace.singlePortalDomain.domain" -}}
{{- if .Values.ingress.host }}
{{ .Values.ingress.host }}
{{- else if .Values.singlePortalDomain.job.env.domain }}
{{ .Values.singlePortalDomain.job.env.domain }}
{{- end }}
{{- end }}

{{/*
Get the Gateway name for ONLYOFFICE Apps
*/}}
{{- define "docspace.gateway.name" -}}
{{- default (printf "%s-gateway" .Release.Name) .Values.gateway.name }}
{{- end }}

{{/*
Get the ID by which Meet and Chat know the portals of this installation
By default, it is a UUID made of the release name and the namespace, so it is the same at every rendering
*/}}
{{- define "docspace.deploymentID" -}}
{{- if .Values.connections.appDeploymentID -}}
    {{- .Values.connections.appDeploymentID -}}
{{- else -}}
    {{- $hash := printf "%s/%s" (include "docspace.namespace" .) .Release.Name | sha256sum -}}
    {{- printf "%s-%s-4%s-8%s-%s" (substr 0 8 $hash) (substr 8 12 $hash) (substr 13 16 $hash) (substr 17 20 $hash) (substr 20 32 $hash) -}}
{{- end -}}
{{- end -}}

{{/*
Get a value for the Secret of Meet or Chat: the specified one, the one the Secret in the cluster already has, or a new one
*/}}
{{- define "docspace.keptSecretValue" -}}
{{- $data := (lookup "v1" "Secret" (include "docspace.namespace" .context) .secret).data | default dict -}}
{{- if .value -}}
    {{- .value -}}
{{- else if hasKey $data .key -}}
    {{- index $data .key | b64dec -}}
{{- else if eq .type "rsa" -}}
    {{- genPrivateKey "rsa" -}}
{{- else if eq .type "hex" -}}
    {{- randAlphaNum 64 | sha256sum -}}
{{- else -}}
    {{- randAlphaNum 40 -}}
{{- end -}}
{{- end -}}

{{/*
Get the origin of the portal for Meet
*/}}
{{- define "docspace.meet.publicURL" -}}
{{- $url := required "meet.publicURL is required when meet.enabled=true, for example https://apps.example.com" .Values.meet.publicURL | trimSuffix "/" -}}
{{- if not (regexMatch "^https?://[^/]+$" $url) -}}
    {{- fail "meet.publicURL must be an origin with no path, for example https://apps.example.com" -}}
{{- end -}}
{{- $url -}}
{{- end -}}

{{/*
Get the addresses that Meet offers to browsers for the media. Empty if they are found through STUN
*/}}
{{- define "docspace.meet.media.advertiseIPs" -}}
{{- $media := .Values.meet.media -}}
{{- if and (not $media.advertiseIPs) (not $media.allowEmptyAdvertiseIPs) (or $media.gateway.enabled (ne $media.service.type "NodePort")) -}}
    {{- fail "meet.media.advertiseIPs is required: set it to the external IP address of the meet-media service or of the Gateway. If the address is not known yet, install with meet.media.allowEmptyAdvertiseIPs=true and set the address with the next upgrade" -}}
{{- end -}}
{{- $media.advertiseIPs -}}
{{- end -}}

{{/*
Return true if a service object should be created for the media of Meet
*/}}
{{- define "docspace.svc.meetMedia.create" -}}
{{- if empty .Values.meet.media.service.existing }}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Get the service name for the media of Meet
*/}}
{{- define "docspace.svc.meetMedia.name" -}}
{{- if .Values.meet.media.service.existing -}}
    {{- printf "%s" (tpl .Values.meet.media.service.existing $) -}}
{{- else -}}
    {{- printf "meet-media" -}}
{{- end -}}
{{- end -}}

{{/*
Get the full name of the Meet Gate service for the meeting server
*/}}
{{- define "docspace.meet.gate.fqdn" -}}
{{- $host := .Values.connections.meetGateHost -}}
{{- if contains "." $host -}}
    {{- $host -}}
{{- else -}}
    {{- printf "%s.%s.svc.%s" $host (include "docspace.namespace" .) .Values.connections.clusterDomain -}}
{{- end -}}
{{- end -}}

{{/*
Return true if the meetings are recorded on the server
*/}}
{{- define "docspace.meet.recording" -}}
{{- if and .Values.meet.enabled .Values.meet.recording.enabled -}}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Return true if the transcripts of videos are made
*/}}
{{- define "docspace.meet.transcripts" -}}
{{- if and .Values.meet.enabled .Values.meet.transcripts.enabled -}}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Return true if each participant's own sound of a recording is kept, for the names in its transcript
*/}}
{{- define "docspace.meet.tracks" -}}
{{- if and (include "docspace.meet.recording" .) (include "docspace.meet.transcripts" .) -}}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Get the name of the PVC with the recordings and transcripts of Meet
*/}}
{{- define "docspace.meet.persistence.name" -}}
{{- if .Values.meet.persistence.existingClaim -}}
    {{- printf "%s" (tpl .Values.meet.persistence.existingClaim $) -}}
{{- else -}}
    {{- printf "meet-data" -}}
{{- end -}}
{{- end -}}

{{/*
The initContainer that makes the directories of the volume and gives them to the UID of the Meet images
*/}}
{{- define "docspace.meet.prepareVolume" -}}
- name: prepare-volume
  image: {{ include "docspace.imageRegistry" (list . .Values.meet.image.registry) }}{{ .Values.meet.image.repository }}:{{ .Values.meet.image.tag }}
  imagePullPolicy: {{ .Values.meet.image.pullPolicy }}
  securityContext:
    runAsUser: 0
  resources: {{- toYaml .Values.meet.persistence.prepareVolume.resources | nindent 4 }}
  command: ['/bin/sh', '-c']
  # A storage that sets the owner itself (an EFS access point) refuses chown, its files are writable without it
  args: ['cd /data && mkdir -p recordings tracks transcripts models && { chown 1000:1000 recordings tracks transcripts models || true; }']
  volumeMounts:
  - name: meet-data
    mountPath: /data
{{- end -}}

{{/*
The common part of the Pod spec of the Meet recorder, tracks and transcriber
Usage: {{ include "docspace.meet.podSpec" (dict "context" $ "service" .Values.meet.recording.recorder) }}
*/}}
{{- define "docspace.meet.podSpec" -}}
{{- $values := .context.Values -}}
serviceAccountName: {{ include "docspace.serviceAccountName" .context }}
enableServiceLinks: false
{{- with .service.nodeAffinity }}
affinity:
  nodeAffinity: {{- toYaml . | nindent 4 }}
{{- end }}
{{- if or $values.nodeSelector .service.nodeSelector }}
nodeSelector: {{- toYaml (default $values.nodeSelector .service.nodeSelector) | nindent 2 }}
{{- end }}
{{- if or $values.tolerations .service.tolerations }}
tolerations: {{- toYaml (default $values.tolerations .service.tolerations) | nindent 0 }}
{{- end }}
{{- if $values.imagePullSecrets }}
imagePullSecrets:
- name: {{ $values.imagePullSecrets }}
{{- end }}
{{- if $values.connections.hostAliases }}
hostAliases: {{- toYaml $values.connections.hostAliases | nindent 0 }}
{{- end }}
{{- if $values.meet.persistence.prepareVolume.enabled }}
initContainers:
{{ include "docspace.meet.prepareVolume" .context }}
{{- end }}
{{- end -}}

{{/*
Get the secret name for Meet
*/}}
{{- define "docspace.meet.secretName" -}}
{{- if .Values.meet.existingSecret -}}
    {{- printf "%s" (tpl .Values.meet.existingSecret $) -}}
{{- else -}}
    {{- printf "docspace-meet" -}}
{{- end -}}
{{- end -}}

{{/*
Get the secret name for Chat
*/}}
{{- define "docspace.chat.secretName" -}}
{{- if .Values.chat.existingSecret -}}
    {{- printf "%s" (tpl .Values.chat.existingSecret $) -}}
{{- else -}}
    {{- printf "docspace-chat" -}}
{{- end -}}
{{- end -}}

{{/*
Return true if PostgreSQL for Meet and Chat should be installed
*/}}
{{- define "docspace.postgresql.create" -}}
{{- if and .Values.postgresql.enabled (or .Values.meet.enabled .Values.chat.enabled) -}}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Get the name of the secret with the password of the PostgreSQL user
*/}}
{{- define "docspace.postgresql.secretName" -}}
{{- if .Values.postgresql.existingSecret -}}
    {{- printf "%s" (tpl .Values.postgresql.existingSecret $) -}}
{{- else -}}
    {{- if and (not .Values.postgresql.enabled) (not .Values.postgresql.password) -}}
        {{- fail "postgresql.password or postgresql.existingSecret is required when postgresql.enabled=false" -}}
    {{- end -}}
    {{- printf "docspace-postgresql" -}}
{{- end -}}
{{- end -}}

{{/*
Get the prefix of the PostgreSQL roles of Meet or Chat: <prefix>_app, <prefix>_admin, <prefix>_owner and others
*/}}
{{- define "docspace.postgresql.rolePrefix" -}}
{{- $prefix := index .context.Values .service "rolePrefix" -}}
{{- if not (regexMatch "^[a-z_][a-z0-9_]{0,50}$" $prefix) -}}
    {{- fail (printf "%s.rolePrefix must have only lowercase letters, digits and underscores and must not start with a digit, for example docspace_com_%s" .service .service) -}}
{{- end -}}
{{- if eq .context.Values.meet.rolePrefix .context.Values.chat.rolePrefix -}}
    {{- fail "meet.rolePrefix and chat.rolePrefix must be different" -}}
{{- end -}}
{{- if eq .context.Values.meet.database .context.Values.chat.database -}}
    {{- fail "meet.database and chat.database must be different" -}}
{{- end -}}
{{- $prefix -}}
{{- end -}}

{{/*
Get the address of PostgreSQL for Meet and Chat: host:port
*/}}
{{- define "docspace.postgresql.address" -}}
{{- if .Values.postgresql.enabled -}}
    {{- printf "docspace-postgresql:5432" -}}
{{- else -}}
    {{- $host := required "postgresql.host is required when postgresql.enabled=false" .Values.postgresql.host -}}
    {{- printf "%s:%s" $host (toString .Values.postgresql.port) -}}
{{- end -}}
{{- end -}}
