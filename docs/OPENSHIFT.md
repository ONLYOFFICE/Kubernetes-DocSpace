# ONLYOFFICE Apps on OpenShift 4.x

## Security Context Constraints (SCC)
> [!NOTE]
> OpenShift enforces strict security policies on pods. ONLYOFFICE Apps requires a compatible SCC because its containers run with non-root UIDs — the application containers as UID 104 and the bundled ONLYOFFICE Docs subchart as UID 101, but some SCCs may conflict with these requirements. Therefore, we recommend assigning the [scc-docspace-components](../sources/scc/docspace-components.yaml) SCC to the relevant service accounts.

The chart ships the `scc-docspace-components` SCC over UID `101`-`1001` in [`sources/scc`](../sources/scc) for the release itself. The external dependencies deployed as described in [DEPENDENCIES.md](./DEPENDENCIES.md) do not need a custom SCC, see [Dependencies on OpenShift](#dependencies-on-openshift).

> [!WARNING]
> Install ONLYOFFICE Apps into a dedicated project. SCCs are not enforced in highly privileged projects such as `default`, `kube-system` and `kube-public`, so an installation there does not reflect how the pods run in a regular project.

## Assign SCC to service accounts
> [!NOTE]
> By default `serviceAccount.create` is `false`, so the pods run under the namespace `default` service account. The `wopi-sa` service account is created by the bundled ONLYOFFICE Docs subchart, and `identity-sa` is used when `identity.serviceAccount.create` is set to `true`.

> [!IMPORTANT]
> You must have `cluster-admin` privileges to manage SCCs.

Apply `scc-docspace-components` and grant it to the service accounts:

```bash
oc apply -f https://raw.githubusercontent.com/ONLYOFFICE/Kubernetes-DocSpace/main/sources/scc/docspace-components.yaml
oc adm policy add-scc-to-user scc-docspace-components -z default -z wopi-sa
```

> [!IMPORTANT]
> `add-scc-to-user -z` grants the SCC inside the current project, so run it after switching to the namespace you install into (`oc project <NAMESPACE>`).

## Dependencies on OpenShift
MySQL, RabbitMQ and Valkey deployed as described in [DEPENDENCIES.md](./DEPENDENCIES.md) do not need a custom SCC: they run under the default `restricted-v2` SCC with the UID that OpenShift assigns from the project range. cert-manager and the RabbitMQ and Valkey operators run under `restricted-v2` as well.

Deploy the dependencies into the project you install ONLYOFFICE Apps into, and take into account:

- RabbitMQ: the Cluster Operator sets `runAsUser: 999` and `fsGroup: 0` on the RabbitMQ pods, which `restricted-v2` rejects. Clear them in the `RabbitmqCluster` manifest, see the note in [Deploy RabbitMQ](./DEPENDENCIES.md#deploy-rabbitmq).
- MySQL and Valkey run under the `default` service account of the project. When `scc-docspace-components` is granted to it, as in the [example](#example-install-command), OpenShift admits these pods under that SCC instead of `restricted-v2`, and they run as UID `101`. They run with any UID, so both SCCs work. If the SCC is granted after the dependencies are deployed, the pods change their UID on the next restart and keep access to their data only if the storage supports `fsGroup`, so grant the SCC before deploying them.
- Services of the dependencies are in your project, so set their FQDN for the project: `connections.redisHost=valkey-valkey.<NAMESPACE>.svc.cluster.local`.

## Set the SCC annotation in the chart
The `openshift.io/required-scc` annotation must be set on the pods, so use `podAnnotations`.

To apply the required SCC to all ONLYOFFICE Apps pods:
```bash
--set podAnnotations."openshift\.io/required-scc"="scc-docspace-components"
```

For the bundled ONLYOFFICE Docs subchart, set it for the pods of each component and job. `docs.commonAnnotations` is applied to the Deployments and Jobs, not to their pods, so it does not select the SCC:
```bash
--set docs.docservice.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
--set docs.converter.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
--set docs.install.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
--set docs.upgrade.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
--set docs.delete.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
--set docs.rollback.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
--set docs.clearCache.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
--set docs.customResources.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
--set docs.wopiKeysGeneration.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
--set docs.wopiKeysDeletion.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components"
```

OpenSearch does not use the global `podAnnotations`, so set the annotation for it separately:
```bash
--set opensearch.podAnnotations."openshift\.io/required-scc"="scc-docspace-components"
```

## Enable security contexts
If you assigned an SCC that requires security contexts, enable them in the chart. With `scc-docspace-components` the `containerSecurityContext` is required: otherwise the SCC assigns UID `101` to the containers, and the ONLYOFFICE Apps containers that run as UID `104` fail to start. The `podSecurityContext` is recommended: it sets the `fsGroup` to the application group `107`, without it the SCC assigns the `fsGroup` from its range.

To enable `podSecurityContext` and `containerSecurityContext`:

```bash
--set podSecurityContext.enabled=true \
--set containerSecurityContext.enabled=true
```

To enable them for the bundled ONLYOFFICE Docs subchart:
```bash
--set docs.podSecurityContext.enabled=true \
--set docs.docservice.containerSecurityContext.enabled=true \
--set docs.proxy.containerSecurityContext.enabled=true \
--set docs.converter.containerSecurityContext.enabled=true \
--set docs.wopiKeysGeneration.job.containerSecurityContext.enabled=true \
--set docs.wopiKeysDeletion.job.containerSecurityContext.enabled=true \
--set docs.install.job.containerSecurityContext.enabled=true \
--set docs.upgrade.job.containerSecurityContext.enabled=true \
--set docs.delete.job.containerSecurityContext.enabled=true \
--set docs.rollback.job.containerSecurityContext.enabled=true \
--set docs.clearCache.job.containerSecurityContext.enabled=true \
--set docs.customResources.job.containerSecurityContext.enabled=true
```

OpenSearch has its own security contexts and runs as UID `1000`. Its `change-volume-owner` init container needs UID 0, so disable it, the volume ownership is handled by `fsGroup`:
```bash
--set opensearch.podSecurityContext.enabled=true \
--set opensearch.containerSecurityContext.enabled=true \
--set opensearch.initContainers.changeVolumeOwner.enabled=false
```

> [!NOTE]
> The `pre-upgrade` job runs a `rootless` init container that needs UID 0, which no non-root SCC allows. On OpenShift the volume ownership is handled by `fsGroup`, so disable it: `--set upgrade.job.initContainers.rootless.enabled=false`.

## Publish ONLYOFFICE Apps via Route
To expose ONLYOFFICE Apps outside the OpenShift cluster, you can use an OpenShift Route. It is created for the `router` service. To enable route creation, set the following parameters:
```bash
--set openshift.route.enabled=true \
--set openshift.route.host=<HOSTNAME>
```

By default the Route is created without the `tls` block. To enable HTTPS, see [Configure TLS for the Route](#configure-tls-for-the-route).

> [!TIP]
> For reference, here is an example route configuration. Use it as a template if you need to create or modify the route manually:

```yaml
apiVersion: route.openshift.io/v1
kind: Route
metadata:
  name: docspace
  namespace: <NAMESPACE>
spec:
  host: <HOSTNAME>
  path: /
  wildcardPolicy: <WILDCARD_POLICY>
  to:
    kind: Service
    name: router
    weight: 100
  port:
    targetPort: 8092
  tls:
    termination: edge
    insecureEdgeTerminationPolicy: Redirect
    # Optional. Without it the default certificate of the OpenShift ingress controller is used
    externalCertificate:
      name: <SECRET_NAME>
```

## Configure TLS for the Route
To terminate TLS (`edge`) on the Route and redirect HTTP to HTTPS, enable it. Without a certificate the Route uses the default certificate of the OpenShift ingress controller:
```bash
--set openshift.route.tls.enabled=true
```

To use your own certificate (OpenShift 4.19+), create a `kubernetes.io/tls` Secret in the release namespace **before** the installation. The API rejects a Route that refers to a missing Secret. Then pass its name:
```bash
--set openshift.route.tls.enabled=true \
--set openshift.route.tls.existingSecret=<SECRET_NAME>
```

The chart also creates a Role and RoleBinding that let the OpenShift router read the Secret. Set `openshift.route.tls.rbac.create=false` to create them yourself.

### Your own certificate
```bash
oc create secret tls <SECRET_NAME> --cert=tls.crt --key=tls.key -n <NAMESPACE>
```

### Let's Encrypt via cert-manager
Create the `Issuer` and `Certificate` before installing ONLYOFFICE Apps, the chart does not create them. cert-manager renews the certificate in the same Secret.

> [!IMPORTANT]
> cert-manager v1.18.1+ must run with the `ACMEHTTP01IngressPathTypeExact=false` feature gate, and `<HOSTNAME>` must be reachable on port 80 from the Internet (HTTP-01).

Install cert-manager with the feature gate (skip it if cert-manager already runs with it):
```bash
helm repo add jetstack https://charts.jetstack.io
helm upgrade --install cert-manager jetstack/cert-manager -n cert-manager --create-namespace \
  --set crds.enabled=true \
  --set featureGates=ACMEHTTP01IngressPathTypeExact=false
```

`issuer.yaml` (replace `<EMAIL>`). For tests use the staging server `https://acme-staging-v02.api.letsencrypt.org/directory` (the certificate is not trusted by browsers):
```yaml
apiVersion: cert-manager.io/v1
kind: Issuer
metadata:
  name: letsencrypt-prod
  namespace: <NAMESPACE>
spec:
  acme:
    email: <EMAIL>
    server: https://acme-v02.api.letsencrypt.org/directory
    privateKeySecretRef:
      name: letsencrypt-prod-account-key
    solvers:
    - http01:
        ingress:
          ingressClassName: openshift-default
```

`certificate.yaml` (`secretName` is the value for `existingSecret`):
```yaml
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: docspace-route-tls
  namespace: <NAMESPACE>
spec:
  secretName: docspace-route-tls
  dnsNames:
  - <HOSTNAME>
  privateKey:
    rotationPolicy: Always
  issuerRef:
    kind: Issuer
    name: letsencrypt-prod
```

Apply them and wait for the certificate:
```bash
oc apply -f issuer.yaml -f certificate.yaml
oc wait certificate/docspace-route-tls -n <NAMESPACE> --for=condition=Ready --timeout=10m
```

Add these parameters to the install command (see the [example](#example-install-command)):
```bash
--set openshift.route.enabled=true \
--set openshift.route.host=<HOSTNAME> \
--set openshift.route.tls.enabled=true \
--set openshift.route.tls.existingSecret=docspace-route-tls
```

After the installation the command should return `200 OK`:
```bash
curl -IsS https://<HOSTNAME>
```

## Example install command

> [!IMPORTANT]
> Deployment of dependencies such as RabbitMQ, Valkey, and Database is not included in the example below. Deploy them first as described in [Dependencies on OpenShift](#dependencies-on-openshift), or set the corresponding parameters to use external services.

> [!NOTE]
> The example lists only the OpenShift-specific parameters. Add the connection parameters from [DEPENDENCIES.md](./DEPENDENCIES.md), for example with `-f dependencies.yaml`. The Valkey host must be set as the FQDN of the service for the namespace you install into.

> [!NOTE]
> The example creates the Route without TLS. To enable HTTPS, see [Configure TLS for the Route](#configure-tls-for-the-route).

Complete example of deploying ONLYOFFICE Apps on OpenShift with the `scc-docspace-components` SCC and route enabled:

```bash
# execute with a user who has cluster-admin permissions
oc new-project <NAMESPACE>
oc apply -f https://raw.githubusercontent.com/ONLYOFFICE/Kubernetes-DocSpace/main/sources/scc/docspace-components.yaml
oc adm policy add-scc-to-user scc-docspace-components -z default -z wopi-sa
oc adm policy who-can use scc scc-docspace-components
# deploy MySQL, RabbitMQ and Valkey into <NAMESPACE> as described in docs/DEPENDENCIES.md
# then, install the chart with any user
helm install apps onlyoffice/apps -n <NAMESPACE> \
  -f dependencies.yaml \
  --set connections.redisHost=valkey-valkey.<NAMESPACE>.svc.cluster.local \
  --set openshift.route.enabled=true \
  --set openshift.route.host=<HOSTNAME> \
  --set podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
  --set docs.docservice.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
  --set docs.converter.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
  --set docs.install.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
  --set docs.upgrade.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
  --set docs.delete.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
  --set docs.rollback.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
  --set docs.clearCache.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
  --set docs.customResources.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
  --set docs.wopiKeysGeneration.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
  --set docs.wopiKeysDeletion.job.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
  --set opensearch.podAnnotations."openshift\.io/required-scc"="scc-docspace-components" \
  --set upgrade.job.initContainers.rootless.enabled=false \
  --set podSecurityContext.enabled=true \
  --set containerSecurityContext.enabled=true \
  --set opensearch.podSecurityContext.enabled=true \
  --set opensearch.containerSecurityContext.enabled=true \
  --set opensearch.initContainers.changeVolumeOwner.enabled=false \
  --set docs.podSecurityContext.enabled=true \
  --set docs.docservice.containerSecurityContext.enabled=true \
  --set docs.proxy.containerSecurityContext.enabled=true \
  --set docs.converter.containerSecurityContext.enabled=true \
  --set docs.wopiKeysGeneration.job.containerSecurityContext.enabled=true \
  --set docs.wopiKeysDeletion.job.containerSecurityContext.enabled=true \
  --set docs.install.job.containerSecurityContext.enabled=true \
  --set docs.upgrade.job.containerSecurityContext.enabled=true \
  --set docs.delete.job.containerSecurityContext.enabled=true \
  --set docs.rollback.job.containerSecurityContext.enabled=true \
  --set docs.clearCache.job.containerSecurityContext.enabled=true \
  --set docs.customResources.job.containerSecurityContext.enabled=true
```
