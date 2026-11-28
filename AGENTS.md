# OnlineStore Infrastructure — Agent Instructions

Kubernetes infrastructure for the OnlineStore microservices platform, deployed to AKS via Helm and Strimzi Kafka.

## Architecture

| Component | Technology | Notes |
|---|---|---|
| App services | 6 .NET 8 microservices + React UI | Deployed as K8s Deployments |
| API gateway | Gateway service (GraphQL federation) | Aggregates auth/product/manager/order |
| Database | Bitnami PostgreSQL subchart | 4 DBs: auth, product, manager, order |
| Cache | Bitnami Redis subchart (standalone) | Single master, no replicas |
| Message broker | Strimzi Kafka (KRaft mode) | Operator in `strimzi` ns, cluster in `onlinestore` ns |
| Ingress | NGINX Ingress + Contour HTTPProxy | See `helm/templates/ingress.yaml` and `graphql-httpproxy.yaml` |

## Key Files

- [`helm/values.yaml`](helm/values.yaml) — Primary configuration: services, ports, resources, DB/Redis/Kafka settings
- [`helm/image-tags.yaml`](helm/image-tags.yaml) — Service image versions (always pass with `-f image-tags.yaml`)
- [`helm/values-stable-infra.yaml`](helm/values-stable-infra.yaml) — Overrides for stable deployments
- [`helm/templates/_helpers.tpl`](helm/templates/_helpers.tpl) — Shared template helpers (fullname, imageRepository, connection string builders)
- [`helm/templates/services.yaml`](helm/templates/services.yaml) — All microservice Deployments + Services (range loop over `.Values.services`)
- [`helm/templates/configmap.yaml`](helm/templates/configmap.yaml) — Env vars for all services
- [`helm/templates/secrets.yaml`](helm/templates/secrets.yaml) — DB/Redis passwords and connection strings (b64enc)
- [`k8s/strimzi-kafka.yaml`](k8s/strimzi-kafka.yaml) — KafkaNodePool + Kafka CRs (applied separately, not via Helm)
- [`.github/workflows/ci_upgrade.yaml`](.github/workflows/ci_upgrade.yaml) — CI pipeline (triggers on `DEV` branch push)

## Service Map

| Key in `.Values.services` | Name | HTTP port | HTTPS/gRPC port |
|---|---|---|---|
| `authService` | auth-service | 5001 | 7001 |
| `productService` | product-service | 5002 | 7002 |
| `managerService` | manager-service | 5003 | 7003 |
| `orderService` | order-service | 5004 | 7004 |
| `gatewayService` | gateway-service | 5000 | — |
| `uiService` | ui-service | 80 | — |

GraphQL endpoints use HTTP/1.1 (HTTP ports); gRPC uses HTTP/2 over HTTPS ports.

## Deploy Commands

```bash
# From repo root — standard upgrade
cd helm
helm dependency update
helm upgrade --install onlinestore . \
  --namespace onlinestore \
  --set image.registry=ghcr.io/store-engine \
  -f image-tags.yaml \
  -f values-stable-infra.yaml \
  --create-namespace \
  --wait --timeout 15m

# Lint before deploy
helm lint . -f image-tags.yaml -f values-stable-infra.yaml

# Dry-run to inspect rendered manifests
helm upgrade --install onlinestore . \
  --namespace onlinestore \
  -f image-tags.yaml \
  --dry-run --debug
```

## Strimzi Kafka

Operator **must be pinned to 0.48.0**. Do NOT upgrade to 0.49.0+. See [STRIMZI-SETUP.md](STRIMZI-SETUP.md).

```bash
# Install/upgrade operator (run before applying k8s/strimzi-kafka.yaml)
helm upgrade --install strimzi-kafka-operator strimzi/strimzi-kafka-operator \
  --version 0.48.0 \
  --namespace strimzi \
  --set watchNamespaces[0]=onlinestore \
  --wait --timeout 5m

# Apply Kafka cluster CRs (separate from Helm)
kubectl apply -f k8s/strimzi-kafka.yaml
kubectl wait --for=condition=Ready kafka/onlinestore-kafka -n onlinestore --timeout=5m
```

Kafka bootstrap: `onlinestore-kafka-kafka-bootstrap:9092`  
Topics are managed by the Strimzi Entity Operator via `k8s/kafka-topics.yaml`.

## Conventions

- **Image tags**: Never hardcode tags in `values.yaml` services section — use `tag: null` and rely on `image-tags.yaml`.
- **Bitnami images**: PostgreSQL and Redis use `tag: "latest"` due to Bitnami registry pruning pinned tags. Do not change to specific versions without verifying registry availability.
- **Namespace ownership**: The `onlinestore` namespace must NOT be Helm-managed (Helm labels/annotations are stripped in CI to prevent deletion on upgrade).
- **Secrets**: Passwords in `values.yaml` are placeholders. Real credentials are injected via CI secrets or external secret management.
- **gRPC + GraphQL**: `productService` and `managerService` run dual HTTP+HTTPS; `ASPNETCORE_HTTP_PROTOCOLS: Http1AndHttp2` is set globally. gRPC calls use HTTPS ports with self-signed dev certs (init container pattern).
- **New service**: Add an entry under `.Values.services` in `values.yaml` and a corresponding tag under `imageTags` in `image-tags.yaml`. The `services.yaml` template handles all Deployments generically via range loop.

## CI/CD

Pipeline file: [`.github/workflows/ci_upgrade.yaml`](.github/workflows/ci_upgrade.yaml)  
Trigger: push to `DEV` branch  
Required secrets: `AZURE_CREDENTIALS`, `RESOURCE_GROUP`, `DOCKERHUB_USERNAME`, `DOCKERHUB_PASSWORD`

The pipeline strips Helm ownership from the namespace before upgrade to prevent accidental namespace deletion.
