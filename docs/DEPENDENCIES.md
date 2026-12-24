# Deploying Dependencies

It is assumed that RabbitMQ will be deployed in a clustered HA mode, MySQL and Valkey as single instances, and that 3 worker nodes with 4 CPU and 8 GiB RAM each will be allocated for them, with the taint `For=dep:NoSchedule` and the label `For=dep` added. If you change these, update the corresponding fields in the manifests below.

Change the number/resources of the worker nodes and the parameter values if necessary.

Each section ends with the ONLYOFFICE Apps parameters for that dependency, and [Parameters for ONLYOFFICE Apps](#parameters-for-onlyoffice-apps) collects all of them into one `dependencies.yaml` file to pass to `helm install` with `-f dependencies.yaml`. The parameters are required: the chart defaults (the `redis-master` host, the `redis` and `rabbitmq` secrets) do not match the dependencies deployed here.

The manifests are applied to the current namespace, and `connections.redisHost` below points to the `default` namespace. If you deploy into another namespace, change it accordingly. For OpenShift, see [Dependencies on OpenShift](./OPENSHIFT.md#dependencies-on-openshift).

## Deploy MySQL Database

MySQL is deployed as a single instance from the official [MySQL image](https://hub.docker.com/_/mysql).

Create a `mysql.yaml` manifest with the following content:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: mysql-root
type: Opaque
stringData:
  rootUser: root
  rootHost: "%"
  rootPassword: "password"

---
apiVersion: v1
kind: Secret
metadata:
  name: mysql
type: Opaque
stringData:
  mysql-password: "password"

---
apiVersion: v1
kind: ConfigMap
metadata:
  name: mysql-config
data:
  docspace.cnf: |
    [mysqld]
    sql_mode=NO_ENGINE_SUBSTITUTION
    max_connections=1000
    max_allowed_packet=1048576000
    group_concat_max_len=2048
    character_set_server=utf8mb3
    collation_server=utf8mb3_general_ci
    skip_name_resolve=ON
    explicit_defaults_for_timestamp=ON

---
apiVersion: v1
kind: Service
metadata:
  name: mysql
spec:
  selector:
    app: mysql
  ports:
  - name: mysql
    port: 3306
    targetPort: 3306

---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: mysql
spec:
  serviceName: mysql
  replicas: 1
  selector:
    matchLabels:
      app: mysql
  template:
    metadata:
      labels:
        app: mysql
    spec:
      nodeSelector:
        For: dep
      tolerations:
      - key: "For"
        operator: "Equal"
        value: "dep"
        effect: "NoSchedule"
      containers:
      - name: mysql
        image: mysql:8.4.8
        env:
        - name: MYSQL_ROOT_PASSWORD
          valueFrom:
            secretKeyRef:
              name: mysql-root
              key: rootPassword
        - name: MYSQL_ROOT_HOST
          valueFrom:
            secretKeyRef:
              name: mysql-root
              key: rootHost
        ports:
        - name: mysql
          containerPort: 3306
        readinessProbe:
          exec:
            command: ["sh", "-c", "mysqladmin ping -uroot -p\"$MYSQL_ROOT_PASSWORD\""]
          periodSeconds: 10
          timeoutSeconds: 10
        livenessProbe:
          exec:
            command: ["sh", "-c", "mysqladmin ping -uroot -p\"$MYSQL_ROOT_PASSWORD\""]
          initialDelaySeconds: 60
          periodSeconds: 20
          timeoutSeconds: 10
        resources:
          requests:
            cpu: 1000m
            memory: 2Gi
          limits:
            cpu: 4000m
            memory: 4Gi
        volumeMounts:
        - name: data
          mountPath: /var/lib/mysql
        - name: config
          mountPath: /etc/mysql/conf.d
      volumes:
      - name: config
        configMap:
          name: mysql-config
  volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      storageClassName: PERSISTENT_STORAGE_CLASS
      accessModes: ["ReadWriteOnce"]
      resources:
        requests:
          storage: 40Gi

---
apiVersion: batch/v1
kind: Job
metadata:
  name: mysql-db-provisioning
spec:
  backoffLimit: 6
  ttlSecondsAfterFinished: 300
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: provisioning
        image: onlyoffice/docs-utils:9.4.1-1
        env:
        - name: DB_HOST
          value: mysql
        - name: DB_PORT
          value: "3306"
        - name: DB_NAME
          value: docspace
        - name: DB_USER
          value: onlyoffice_user
        - name: ADMIN_USER
          valueFrom:
            secretKeyRef:
              name: mysql-root
              key: rootUser
        - name: ADMIN_PASSWORD
          valueFrom:
            secretKeyRef:
              name: mysql-root
              key: rootPassword
        - name: DB_PASSWORD
          valueFrom:
            secretKeyRef:
              name: mysql
              key: mysql-password
        command: ["/bin/sh", "-c"]
        args:
        - |
          set -e
          until mysql -h"$DB_HOST" -P"$DB_PORT" -u"$ADMIN_USER" -p"$ADMIN_PASSWORD" -e "SELECT 1" >/dev/null 2>&1; do
            echo "waiting for MySQL at $DB_HOST:$DB_PORT"
            sleep 5
          done
          mysql -h"$DB_HOST" -P"$DB_PORT" -u"$ADMIN_USER" -p"$ADMIN_PASSWORD" <<EOSQL
          CREATE DATABASE IF NOT EXISTS \`$DB_NAME\` CHARACTER SET utf8mb3 COLLATE utf8mb3_general_ci;
          CREATE USER IF NOT EXISTS '$DB_USER'@'%' IDENTIFIED BY '$DB_PASSWORD';
          ALTER USER '$DB_USER'@'%' IDENTIFIED BY '$DB_PASSWORD';
          GRANT ALL PRIVILEGES ON \`$DB_NAME\`.* TO '$DB_USER'@'%';
          FLUSH PRIVILEGES;
          EOSQL
          echo "database $DB_NAME and user $DB_USER are ready"
```

> **Note:**\
> In the `mysql-root` and `mysql` secrets, specify your own passwords.

> **Note:**\
> The image tag is set to `8.4.8`, the 8.4 LTS branch, which has been tested with DocSpace.

> **Note:**\
> The database and the user for DocSpace are created by the `mysql-db-provisioning` job. It waits until MySQL is available.

Apply the created manifest:

```bash
kubectl apply -f mysql.yaml
```

Wait until the database and the user are created:

```bash
kubectl wait --for=condition=complete job/mysql-db-provisioning --timeout=10m
```

The parameters for ONLYOFFICE Apps:

```yaml
docs:
  connections:
    dbType: mysql
    dbHost: mysql
    dbUser: onlyoffice_user
    dbPort: "3306"
    dbName: docspace
    dbExistingSecret: mysql
    dbSecretKeyName: mysql-password

connections:
  mysqlHost: mysql
  mysqlPort: "3306"
  mysqlDatabase: docspace
  mysqlUser: onlyoffice_user
  mysqlExistingSecret: mysql
  mysqlSecretKeyPassword: mysql-password
```

## Deploy RabbitMQ

[RabbitMQ Cluster Operator](https://www.rabbitmq.com/kubernetes/operator/operator-overview)

> **Note:**\
> Cluster Operator 2.20+ requires cert-manager to be installed. If cert-manager is not present in the cluster and installing it is undesirable, use Cluster Operator ≤ 2.19.

Install [cert-manager](https://cert-manager.io/docs/installation/helm/) (skip it if cert-manager is already installed in the cluster):

```bash
helm repo add jetstack https://charts.jetstack.io
helm repo update

helm install cert-manager --version v1.20.2 jetstack/cert-manager \
  --namespace cert-manager \
  --create-namespace \
  --set crds.enabled=true
```

> **Note:**\
> Do not add `config.enableGatewayAPI=true` here unless the Gateway API CRDs are installed in the cluster: without them cert-manager fails to start. To expose ONLYOFFICE Apps via Gateway API, see [GATEWAY.md](./GATEWAY.md#expose-onlyoffice-apps-via-https-using-the-lets-encrypt-certificate).

Install the RabbitMQ Cluster Operator:

```bash
kubectl apply -f https://github.com/rabbitmq/cluster-operator/releases/download/v2.22.3/cluster-operator.yml
```

For more details, see [here](https://github.com/rabbitmq/cluster-operator).

Create a `rabbitmq.yaml` manifest with the following content:

```yaml
apiVersion: rabbitmq.com/v1beta1
kind: RabbitmqCluster
metadata:
  name: rabbitmq
spec:
  replicas: 3
  persistence:
    storageClassName: PERSISTENT_STORAGE_CLASS
    storage: 10Gi
  rabbitmq:
    additionalConfig: |
      default_user = onlyoffice
      cluster_partition_handling = autoheal
      queue_leader_locator = balanced
  resources:
    requests:
      cpu: 500m
      memory: 1Gi
    limits:
      cpu: 4000m
      memory: 4Gi
  tolerations:
    - key: "For"
      operator: "Equal"
      value: "dep"
      effect: "NoSchedule"
  affinity:
    nodeAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
        nodeSelectorTerms:
          - matchExpressions:
              - key: For
                operator: In
                values:
                  - dep
    podAntiAffinity:
      preferredDuringSchedulingIgnoredDuringExecution:
      - podAffinityTerm:
          labelSelector:
            matchExpressions:
            - key: app.kubernetes.io/name
              operator: In
              values:
              - rabbitmq
          topologyKey: kubernetes.io/hostname
        weight: 100
```

> **Note:**\
> `spec.persistence.storage` must not be less than `disk_free_limit.absolute` (2GB by default) to avoid triggering a disk alarm, which would block the publisher.

> **Note:**\
> The metrics exporter is enabled by default. The Cluster Operator deploys
> RabbitMQ with the `rabbitmq_prometheus` plugin activated, exposing Prometheus
> metrics on port `15692` (`/metrics`).

> **Note:**\
> On OpenShift, the `restricted-v2` SCC rejects the `runAsUser: 999` and `fsGroup: 0` that the Cluster Operator sets on the RabbitMQ pods. Clear them by adding the following to the `spec` of the `RabbitmqCluster`, so that OpenShift assigns the UID from the project range:
>
> ```yaml
>   override:
>     statefulSet:
>       spec:
>         template:
>           spec:
>             securityContext: {}
>             containers: []
>             initContainers:
>               - name: setup-container
>                 securityContext: {}
> ```

Apply the created manifest:

```bash
kubectl apply -f rabbitmq.yaml
kubectl wait --for=jsonpath='{.status.conditions[?(@.type=="AllReplicasReady")].status}'=True rabbitmqcluster/rabbitmq --timeout=10m
```

The parameters for ONLYOFFICE Apps:

```yaml
docs:
  connections:
    amqpType: rabbitmq
    amqpHost: rabbitmq
    amqpPort: "5672"
    amqpVhost: "/"
    amqpUser: onlyoffice
    amqpProto: amqp
    amqpExistingSecret: rabbitmq-default-user
    amqpSecretKeyName: password

connections:
  brokerHost: rabbitmq
  brokerPort: "5672"
  brokerVhost: "/"
  brokerUser: onlyoffice
  brokerProto: amqp
  brokerExistingSecret: rabbitmq-default-user
  brokerSecretKeyName: password
```

## Deploy Valkey

[Valkey Cluster Operator](https://github.com/valkey-io/valkey-operator)

Install the Valkey Cluster Operator:

```bash
helm repo add valkey https://valkey.io/valkey-helm/
helm repo update

helm install valkey --version 0.5.0 valkey/valkey-operator \
  --namespace valkey-operator-system \
  --create-namespace
```

For more details, see [here](https://github.com/valkey-io/valkey-helm/tree/main/valkey-operator).

Create a `valkey.yaml` manifest with the following content:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: docs-valkey-cluster
type: Opaque
stringData:
  valkey-password: "password"

---
apiVersion: valkey.io/v1alpha1
kind: ValkeyCluster
metadata:
  name: valkey
spec:
  shards: 1
  replicas: 0
  config:
    appendonly: "yes"
  persistence:
    size: 10Gi
    storageClassName: PERSISTENT_STORAGE_CLASS
  users:
    - name: default
      passwordSecret:
        name: docs-valkey-cluster
        keys: [valkey-password]
      permissions: "+@all ~* &*"
  resources:
    requests:
      cpu: 500m
      memory: 1Gi
    limits:
      cpu: 4000m
      memory: 4Gi
  scheduling:
    nodeSelector:
      For: dep
    tolerations:
      - key: "For"
        operator: "Equal"
        value: "dep"
        effect: "NoSchedule"
  exporter:
    enabled: true
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
      limits:
        cpu: 2000m
        memory: 2Gi
```

> **Note:**\
> In the `docs-valkey-cluster` secret, specify your own password for the `valkey-password` key.

> **Note:**\
> ONLYOFFICE Apps supports Valkey with one shard only, keep `spec.shards: 1`. With several shards users cannot log in: the distributed lock of ONLYOFFICE Apps runs Lua scripts that access keys in different hash slots, and Valkey rejects them with `Script attempted to access a non local key in a cluster node script`. A replica (`spec.replicas: 1`) can be added: ONLYOFFICE Apps works with it. The replica keeps a copy of the data, but with one shard it is not promoted automatically when the primary fails: Valkey Cluster needs a majority of primaries to vote for a failover. Until Kubernetes restarts the primary, Valkey is unavailable.

> **Note:**\
> `appendonly: "yes"` keeps the data when the Valkey pod restarts. Without it Valkey starts from its last RDB snapshot, and the OAuth scopes cached by ONLYOFFICE Apps are lost until the `identity-api` and `identity-authorization` pods are restarted.

> **Note:**\
> The metrics exporter is enabled with `spec.exporter.enabled: true`. Each pod runs a `metrics-exporter`
> sidecar exposing Prometheus metrics on port `9121` (`/metrics`). Keep `enabled: true` whenever the
> `exporter` block is present: the operator turns the exporter on by default only when the block is
> omitted, so `exporter` with `resources` alone disables it. To disable it, set `spec.exporter.enabled: false`.

Apply the created manifest:

```bash
kubectl apply -f valkey.yaml
kubectl wait --for=condition=Ready valkeycluster/valkey --timeout=10m
```

The parameters for ONLYOFFICE Apps:

```yaml
docs:
  connections:
    redisConnectorName: redis
    redisUser: default
    ## Only DB 0 is used in the cluster version
    redisDBNum: "0"
    redisClusterNodes:
    - valkey-valkey:6379
    redisExistingSecret: docs-valkey-cluster
    redisSecretKeyName: valkey-password
    redisNoPass: false

connections:
  redisHost: valkey-valkey.default.svc.cluster.local
  redisPort: "6379"
  redisUser: default
  ## Only DB 0 is used in the cluster version
  redisDB: "0"
  redisExistingSecret: docs-valkey-cluster
  redisSecretKeyName: valkey-password
  redisNoPass: false
```

## Parameters for ONLYOFFICE Apps

Create a `dependencies.yaml` file with the parameters of all the dependencies above:

```yaml
connections:
  mysqlHost: mysql
  mysqlPort: "3306"
  mysqlDatabase: docspace
  mysqlUser: onlyoffice_user
  mysqlExistingSecret: mysql
  mysqlSecretKeyPassword: mysql-password
  brokerHost: rabbitmq
  brokerPort: "5672"
  brokerVhost: "/"
  brokerUser: onlyoffice
  brokerProto: amqp
  brokerExistingSecret: rabbitmq-default-user
  brokerSecretKeyName: password
  redisHost: valkey-valkey.default.svc.cluster.local
  redisPort: "6379"
  redisUser: default
  ## Only DB 0 is used in the cluster version
  redisDB: "0"
  redisExistingSecret: docs-valkey-cluster
  redisSecretKeyName: valkey-password
  redisNoPass: false

docs:
  connections:
    dbType: mysql
    dbHost: mysql
    dbUser: onlyoffice_user
    dbPort: "3306"
    dbName: docspace
    dbExistingSecret: mysql
    dbSecretKeyName: mysql-password
    amqpType: rabbitmq
    amqpHost: rabbitmq
    amqpPort: "5672"
    amqpVhost: "/"
    amqpUser: onlyoffice
    amqpProto: amqp
    amqpExistingSecret: rabbitmq-default-user
    amqpSecretKeyName: password
    redisConnectorName: redis
    redisUser: default
    ## Only DB 0 is used in the cluster version
    redisDBNum: "0"
    redisClusterNodes:
    - valkey-valkey:6379
    redisExistingSecret: docs-valkey-cluster
    redisSecretKeyName: valkey-password
    redisNoPass: false
```

Pass it when installing ONLYOFFICE Apps:

```bash
helm install [RELEASE_NAME] -f values.yaml -f dependencies.yaml onlyoffice/apps
```
