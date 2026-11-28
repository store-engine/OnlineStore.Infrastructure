# Strimzi Kafka Operator Setup

## Overview
This project uses Strimzi Kafka Operator to manage Apache Kafka clusters in Kubernetes. The operator is installed via Helm chart and watches the `onlinestore` namespace for Kafka custom resources.

## Version Pinning
**Important**: The operator is pinned to version **0.48.0** to match the existing CRD versions (v1beta2) in the cluster.

### Why 0.48.0?
- Existing cluster CRDs support: `v1beta2`, `v1beta1`, `v1alpha1`
- Operator 0.49.0+ expects API version `kafka.strimzi.io/v1` which is not present in current CRDs
- Using 0.49.0 causes entity-operator CrashLoopBackOff with "404 Not Found" errors

## Installation

### Automated (CI Pipeline)
The CI pipeline (`.github/workflows/ci_upgrade.yaml`) automatically:
1. Creates `strimzi` namespace
2. Installs/upgrades Strimzi operator 0.48.0 via Helm
3. Applies Kafka cluster manifest (`k8s/strimzi-kafka.yaml`)
4. Waits for cluster readiness

### Manual Installation
```bash
# Create namespace
kubectl create namespace strimzi

# Add Helm repo
helm repo add strimzi https://strimzi.io/charts
helm repo update

# Install operator (pinned to 0.48.0)
helm install strimzi-kafka-operator strimzi/strimzi-kafka-operator \
  --version 0.48.0 \
  --namespace strimzi \
  --set watchNamespaces[0]=onlinestore \
  --wait --timeout 5m

# Apply Kafka cluster
kubectl apply -f k8s/strimzi-kafka.yaml

# Wait for readiness
kubectl wait --for=condition=Ready kafka/onlinestore-kafka -n onlinestore --timeout=5m
```

## Components Deployed

### Strimzi Operator (namespace: strimzi)
- **Deployment**: `strimzi-cluster-operator`
- **Watches**: `onlinestore` namespace for Kafka CRs
- **Manages**: Kafka clusters, node pools, topics, users

### Kafka Cluster (namespace: onlinestore)
- **Name**: `onlinestore-kafka`
- **Mode**: KRaft (no ZooKeeper)
- **Broker pods**: `onlinestore-kafka-kafka-pool-0` (1 replica)
- **Entity operator**: `onlinestore-kafka-entity-operator` (topic + user operators)
- **Bootstrap service**: `onlinestore-kafka-kafka-bootstrap:9092`

## Kafka Configuration
See `k8s/strimzi-kafka.yaml`:
- **Kafka version**: 4.0.0
- **Metadata version**: 4.0-IV0
- **Listeners**:
  - `plain` (port 9092): Internal plaintext
  - `tls` (port 9093): Internal TLS
- **Replication factors**: 1 (single broker, dev/test)

## Troubleshooting

### Entity Operator CrashLoopBackOff
**Symptoms**: Pod `onlinestore-kafka-entity-operator-*` repeatedly crashes with:
```
Failure executing: GET at: https://.../apis/kafka.strimzi.io/v1/namespaces/onlinestore/kafkatopics
Message: Not Found
```

**Cause**: Operator version mismatch with CRD versions.

**Resolution**:
1. Check installed CRD versions:
   ```bash
   kubectl get crd kafkatopics.kafka.strimzi.io -o jsonpath="{.spec.versions[*].name}"
   ```
2. If only `v1beta2 v1beta1 v1alpha1` present, ensure operator is 0.48.0:
   ```bash
   helm list -n strimzi
   ```
3. Downgrade if needed:
   ```bash
   helm uninstall strimzi-kafka-operator -n strimzi
   helm install strimzi-kafka-operator strimzi/strimzi-kafka-operator \
     --version 0.48.0 \
     --namespace strimzi \
     --set watchNamespaces[0]=onlinestore
   ```

### Kafdrop Connection Issues
**Symptoms**: Kafdrop crashes with "No resolvable bootstrap urls".

**Resolution**: Ensure `values.yaml` has correct broker endpoint:
```yaml
appKafka:
  brokers: "onlinestore-kafka-kafka-bootstrap:9092"
```

## Upgrading to Newer Strimzi Version

To upgrade operator to 0.49.0+ (requires CRD v1 support):

1. **Apply new CRDs** (includes v1):
   ```bash
   helm show crds strimzi/strimzi-kafka-operator --version 0.49.0 | kubectl apply -f -
   ```

2. **Verify v1 available**:
   ```bash
   kubectl get crd kafkatopics.kafka.strimzi.io -o jsonpath="{.spec.versions[*].name}"
   # Should include: v1 v1beta2 v1beta1 v1alpha1
   ```

3. **Upgrade operator**:
   ```bash
   helm upgrade strimzi-kafka-operator strimzi/strimzi-kafka-operator \
     --version 0.49.0 \
     --namespace strimzi \
     --set watchNamespaces[0]=onlinestore
   ```

4. **Update pinned version** in CI workflow and this doc.

## Resources
- [Strimzi Documentation](https://strimzi.io/docs/operators/latest/)
- [Helm Chart Repo](https://strimzi.io/charts/)
- [GitHub Releases](https://github.com/strimzi/strimzi-kafka-operator/releases)
