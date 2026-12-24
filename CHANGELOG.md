# Changelog

## 4.1.0

### New Features

* Added TLS for the OpenShift Route (`openshift.route.tls.enabled`, disabled by default) with a certificate from an existing Secret, for example one issued by cert-manager. See [OpenShift](docs/OPENSHIFT.md#configure-tls-for-the-route)

### Changes

* Removed the Socket application: the Studio application serves `/socket.io` now, and the Router sends it there. The `socket.*` and `connections.socketHost` parameters are removed; an upgrade deletes the `socket` Deployment, Service and HorizontalPodAutoscaler
* This version of the chart needs images whose Studio serves `/socket.io`. With the `4.0.0` images there are no live updates: their Studio does not have it. Update `images.tag` together with the chart
* Added the headless `studio-headless` Service. Studio marks the session IDs of `/socket.io` with its pod IP (`SOCKET_NODE_ADDRESS`), and the Router sends the long polling requests of a session to the pod with that mark, so that these connections work with several Studio replicas behind any load balancer, Ingress Controller or Gateway. When Studio pods come or go, the clients of a changed pod open a new session
* A stopping Studio pod waits 15 seconds in a `preStop` hook (`studio.lifecycleHooks`) before it closes its `/socket.io` sessions, so that the Router replicas stop sending it their requests first, and `studio.terminationGracePeriodSeconds` (45 by default) keeps the 30 seconds it had to shut down after it
* The Identity applications run the .NET service instead of the Java ones. This version of the chart needs images with the .NET Identity: update `images.tag` together with the chart
* Identity moves the OAuth2 applications of the Java version when it starts and needs the same `SPRING_APPLICATION_ENCRYPTION_SECRET`: keep the `identity.secret.*` values on upgrade
* Removed the parameters that only the Java Identity used: `identity.env.springProfilesActive`, `identity.env.multicast.enabled`, `identity.env.kubernetes.enabled`, `identity.env.grpcClientAddress.*`, `identity.authorization.containerPorts.grpc` and `identity.api.containerPorts.grpc`. The `identity-cache` Service, the `identity-role` Role and the `identity-rolebinding` RoleBinding of the Hazelcast cluster are removed too
* Removed the `identity.serviceAccount.*` parameters and the `identity-sa` ServiceAccount, which gave the Java Identity access to the Kubernetes API for the Hazelcast cluster. The Identity applications use the common `serviceAccount` now, as the other applications do
* `identity.env.region` must be 1 to 16 letters and digits, or empty for `local`: with any other value, such as `eu-west-1`, the chart fails to render, because Identity would use `local` instead of it
* The `extraConf` files are now mounted to the Identity applications
* Updated the ONLYOFFICE Docs subchart to 7.1.0
* The dependencies are no longer deployed from the bitnami Helm charts. [DEPENDENCIES.md](docs/DEPENDENCIES.md) now deploys MySQL 8.4 as a StatefulSet from the official image, RabbitMQ with the RabbitMQ Cluster Operator and Valkey with the Valkey Operator, and lists the ONLYOFFICE Apps parameters for them in one `dependencies.yaml` file. The chart defaults for the connections are unchanged, so existing installations are not affected
* Removed `sources/mysql_values.yaml` and the `scc-helm-components` SCC (`sources/scc/helm-components.yaml`): the new dependencies run under the default `restricted-v2` SCC on OpenShift. See [Dependencies on OpenShift](docs/OPENSHIFT.md#dependencies-on-openshift)

## 4.0.0

### New Features

* Added the ability to expose ONLYOFFICE Apps via an OpenShift Route
* Added the ability to connect via Gateway API

### Changes

* Renamed the chart to `apps`. It is now installed as `onlyoffice/apps`. See [Migration](docs/MIGRATION.md) for upgrade instructions
* Renamed the application images from `onlyoffice/docspace-*` to `onlyoffice/apps-*`
* The `scc-docspace-components` SCC now allows UIDs `101`-`1001` and drops all capabilities. See [OPENSHIFT.md](docs/OPENSHIFT.md) for the deployment to OpenShift

## 3.4.0

### New Features

* Added a common image registry for ONLYOFFICE DocSpace services and jobs

### Changes

* Released ONLYOFFICE DocSpace v3.7.2
* The default Kubernetes Nginx Ingress Controller has been replaced with F5 NGINX Ingress Controller

## 3.3.0

### New Features

* Added Telegram, AI and MCP service
* Added the ability to configure the portal domain used in the e-mail notification

### Changes

* Released ONLYOFFICE DocSpace v3.6.1
* Disabled hazelcast for identity services by default
* Removed library sharing (PVC `files-data` and `people-data`) between containers

## 3.2.0

### New Features

* Added SDK service
* For Identity services, [the ability has been added](https://github.com/ONLYOFFICE/Kubernetes-DocSpace?tab=readme-ov-file#4-encryption-key-management-for-identity) to specify an existing secret containing encryption key, set a value, or generate a new one with a random value
* Added the ability to specify multiple hostname for Ingress
* Added the ability to set up the hostAliases
* Added the ability to set up the certificate request in Let's Encrypt

### Changes

* Released ONLYOFFICE DocSpace v3.2.1
* Changed ports for Login and Doceditor services

## 3.1.0

### New Features

* Added the ability set up Horizontal Pod Autoscaling
* Added the `global.installationType` parameter, which also affects the edition type (Community/Enterprise/Developer) of the built-in Docs if its installation is enabled (docs.enabled=true)
* Added the ability to set additional custom env variables for containers
* Added the ability to add additional custom volumes for containers

### Changes

* Released ONLYOFFICE DocSpace v3.0.4
* The `connections.installationType` parameter has been replaced with `global.installationType`. The value for `connections.installationType` is now derived from `global.installationType`

## 3.0.1

### Changes

* Released ONLYOFFICE DocSpace v3.0.1

## 3.0.0

### New Features

* Added OAuth2.0 service
* Added [Helm Docs](https://github.com/ONLYOFFICE/Kubernetes-Docs/tree/master) Subchart

### Changes

* Released ONLYOFFICE DocSpace v3.0.0
* Docker version of the Docs for DocSpace has been changed with Kubernetes Docs version

## 2.4.1

### Changes

* Released ONLYOFFICE DocSpace v2.6.3

## 2.4.0

### New Features

* Added the ability to run rootless containers

### Changes

* Released ONLYOFFICE DocSpace v2.6.2

## 2.3.0

### New Features

* Added the ability to set up container `lifecycle` hooks

### Changes

* Released ONLYOFFICE DocSpace v2.6.0
* Various images of service containers have been replaced with one already configured image with utils

### Fixes

* Fixed MySQL 8.4 startup error

## 2.2.0

### New Features

* Added the ability set up `annotations` for all the deployed resources
* Added the ability to set up its own `podAnnotations` for each service or define them globally

### Changes

* Released v2.5.1 of ONLYOFFICE DocSpace

## 2.1.0

### New Features

* Added the ability to set up `kind` for services. By default, `Deployment`
* Added the ability to choose which services to deploy
* Added the ability to set up its own `podSecurityContext` and `containerSecurityContext` for each service or define them globally 
* Added the ability to set up custom `podAntiAffinity`
* Added the ability to set up its own `nodeSelector` and `tolerations` for each service or define them globally

### Changes

* Released v2.5.0 of ONLYOFFICE DocSpace
* Using an already configured image for the `helm test` command
* Replaced ElasticSearch with OpenSearch
* Removed ipv6 disabling for localhost in router

## 2.0.3

### Changes

* Released v2.0.3 of ONLYOFFICE DocSpace

## 2.0.2

### Changes

* Released v2.0.2 of ONLYOFFICE DocSpace

## 2.0.1

### Changes

* Updated the Security Context Constraints policy for OpenShift

## 2.0.0

### New Features

* Added the ability set up custom Init Containers
* Added an Init Container that checks the availability of the database
* Added `helm test` for DocSpace launch testing and connected dependencies availability testing
* Added `NOTES.txt`

### Changes

* Released v2.0.0 of ONLYOFFICE DocSpace

## 1.2.0

### New Features

* Uses OpenResty as a routing service

### Changes

* Changes the name of the routing service

### Fixes

* Fixed services run errors

## 1.1.0

### New Features

* Added Healthchecks service
* Added the ability set up custom `labels`, `nodeAffinity`, `podAffinity` and `namespace`
* Added the ability to specify an existing `ServiceAccount` or create a new one
* Automated installation of Elasticsearch
* Added the ability to specify existing Secrets

### Changes

* Changes have been made to the installation of dependencies
* Released v1.1.1 of ONLYOFFICE DocSpace

### Fixes

* Fixed Ingress Class definition
* Fixed errors in the run of Init Containers
* Fixed `selector` for deployment services
* Fixed the path for the license in the local ONLYOFFICE Docs
* Fixed proxy error when connecting an external ONLYOFFICE Docs

## 1.0.0

* Initial release
