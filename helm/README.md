# OnlineStore Helm Chart

This Helm chart deploys the OnlineStore microservices application to Kubernetes.

## Prerequisites

- Kubernetes 1.19+
- Helm 3.2.0+
- PV provisioner support in the underlying infrastructure (for persistent storage)
- `ghcr-secret` in the target namespace for private GHCR application images

## Installing the Chart

### Add Required Helm Repositories

```bash
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update
```

### Install with Default Values (Development)

```bash
# Install dependencies
helm dependency update

# Install the chart
helm install onlinestore ./helm/onlinestore \
  --namespace onlinestore \
  --create-namespace \
  --set image.registry=ghcr.io/store-engine
```

### Install for Production

```bash
# Install with production values
helm install onlinestore ./helm/onlinestore \
  --namespace onlinestore \
  --create-namespace \
  --values ./helm/onlinestore/values-production.yaml \
  --set image.registry=ghcr.io/store-engine \
  --set database.postgres.host=your-postgres-host \
  --set appRedis.host=your-redis-host \
  --set appKafka.host=your-kafka-host
```

## Uninstalling the Chart

```bash
helm uninstall onlinestore --namespace onlinestore
kubectl delete namespace onlinestore
```

## Configuration

The following table lists the configurable parameters and their default values.

| Parameter | Description | Default |
| --------- | ----------- | ------- |
| `image.registry` | Container image registry | `ghcr.io/store-engine` |
| `image.pullPolicy` | Image pull policy | `IfNotPresent` |
| `namespace.create` | Create namespace | `true` |
| `namespace.name` | Namespace name | `onlinestore` |
| `environment` | Application environment | `Development` |
| `services.authService.enabled` | Enable auth service | `true` |
| `services.authService.replicaCount` | Auth service replica count | `2` |
| `postgresql.enabled` | Enable PostgreSQL subchart | `true` |
| `redis.enabled` | Enable Redis subchart | `true` |
| `kafka.enabled` | Enable Kafka subchart | `true` |
| `ingress.enabled` | Enable ingress | `true` |
| `monitoring.enabled` | Enable monitoring | `false` |

## Examples

### Development Deployment

```bash
# Deploy for local development
helm install onlinestore ./helm/onlinestore \
  --set image.registry=localhost:5000 \
  --set ingress.hosts[0].host=qa.onlinestore.local \
  --set ingress.hosts[1].host=onlinestore-api.local
```

### Production Deployment with External Services

```bash
# Deploy with external databases
helm install onlinestore ./helm/onlinestore \
  --values values-production.yaml \
  --set image.registry=ghcr.io/store-engine \
  --set postgresql.enabled=false \
  --set redis.enabled=false \
  --set kafka.enabled=false \
  --set database.postgres.host=prod-postgres.example.com \
  --set appRedis.host=prod-redis.example.com \
  --set appKafka.host=prod-kafka.example.com
```

### Custom Resource Limits

```bash
# Deploy with custom resource limits
helm install onlinestore ./helm/onlinestore \
  --set services.authService.resources.limits.cpu=1000m \
  --set services.authService.resources.limits.memory=1Gi \
  --set services.authService.autoscaling.maxReplicas=10
```

## Monitoring and Observability

### Port Forwarding for Local Access

```bash
# Access UI
kubectl port-forward service/ui-service 3000:3000 -n onlinestore

# Access API Gateway
kubectl port-forward service/gateway-service 5000:5000 -n onlinestore

# Access Kafdrop (if enabled)
kubectl port-forward service/kafdrop 9000:9000 -n onlinestore
```

### Viewing Logs

```bash
# View auth service logs
kubectl logs -f deployment/auth-service-deployment -n onlinestore

# View all service logs
kubectl logs -f -l app.kubernetes.io/name=onlinestore -n onlinestore
```

### Scaling Services

```bash
# Scale auth service
kubectl scale deployment auth-service-deployment --replicas=5 -n onlinestore

# Or use Helm upgrade
helm upgrade onlinestore ./helm/onlinestore \
  --set services.authService.replicaCount=5 \
  --reuse-values
```

## Troubleshooting

### Check Pod Status

```bash
kubectl get pods -n onlinestore
kubectl describe pod <pod-name> -n onlinestore
```

### Check Service Status

```bash
kubectl get services -n onlinestore
kubectl describe service <service-name> -n onlinestore
```

### Check Ingress

```bash
kubectl get ingress -n onlinestore
kubectl describe ingress onlinestore-ingress -n onlinestore
```

### Database Connection Issues

```bash
# Check database connectivity
kubectl exec -it deployment/auth-service-deployment -n onlinestore -- \
  sh -c 'apt-get update && apt-get install -y postgresql-client && \
  psql $CONNECTION_STRING -c "SELECT version();"'
```

## Customization

### Custom Values File

Create a custom values file for your environment:

```yaml
# my-values.yaml
image:
  registry: ghcr.io/store-engine

services:
  authService:
    replicaCount: 3
    resources:
      requests:
        cpu: 500m
        memory: 512Mi

ingress:
  hosts:
    - host: myapp.example.com
      paths:
        - path: /
          service: ui-service
          port: 3000
```

Then install with:

```bash
helm install onlinestore ./helm/onlinestore -f my-values.yaml
```

## Dependencies

This chart depends on the following subcharts:

- [postgresql](https://github.com/bitnami/charts/tree/master/bitnami/postgresql)
- [redis](https://github.com/bitnami/charts/tree/master/bitnami/redis)  
- [kafka](https://github.com/bitnami/charts/tree/master/bitnami/kafka)

These are automatically installed when you run `helm dependency update`.
