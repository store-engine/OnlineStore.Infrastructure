# OnlineStore.Infrastructure

Kubernetes infrastructure for OnlineStore application using Helm charts and Strimzi Kafka.

## Components

- **Helm Chart**: Application deployment with Bitnami Redis, PostgreSQL, and Kafdrop
- **Strimzi Kafka**: KRaft-mode Kafka cluster (operator version 0.48.0)
- **CI/CD**: GitHub Actions workflow for automated deployments to AKS

## Quick Start

### Prerequisites
- Azure CLI
- kubectl
- Helm 3.x
- Access to AKS cluster
- A private GHCR package read token and `ghcr-secret` in the `onlinestore` namespace

### Deploy Infrastructure

```bash
# Navigate to helm directory
cd helm

# Update dependencies
helm dependency update

# Deploy to cluster
helm upgrade --install onlinestore . \
  --namespace onlinestore \
  --set image.registry=ghcr.io/store-engine \
  --set redis.image.tag=latest \
  --set postgresql.image.tag=latest \
  -f image-tags.yaml \
  -f values-stable-infra.yaml \
  --create-namespace \
  --wait --timeout 15m
```

Create `ghcr-secret` from a locally entered classic GitHub PAT with only
`read:packages`. Authorize the token for organization SSO if required. Never store
the PAT in chart values or commit it to this repository. The legacy ACR registry can
still be selected manually for rollback while the old packages remain available.

## Documentation

- [Strimzi Kafka Setup](./STRIMZI-SETUP.md) - Operator installation and troubleshooting
- [Helm Chart Values](./helm/values.yaml) - Configuration options
- [CI Workflow](./.github/workflows/ci_upgrade.yaml) - Automated deployment pipeline

## Key Configuration

### Image Tags
Redis and PostgreSQL use `latest` tags due to Bitnami image pruning policy. See `values.yaml`:
```yaml
postgresql:
  image:
    tag: "latest"
redis:
  image:
    tag: "latest"
```

### Kafka Bootstrap
Application services connect to Kafka via:
```yaml
appKafka:
  brokers: "onlinestore-kafka-kafka-bootstrap:9092"
```

## Troubleshooting

Common issues and solutions are documented in [STRIMZI-SETUP.md](./STRIMZI-SETUP.md).
