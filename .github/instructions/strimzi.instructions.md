---
applyTo: "k8s/**"
---

# Strimzi Kafka Instructions

See [STRIMZI-SETUP.md](../../STRIMZI-SETUP.md) for full setup and troubleshooting.

## Critical Constraints

- Operator version is **pinned to 0.48.0**. Do NOT suggest upgrading — 0.49.0+ requires `kafka.strimzi.io/v1` CRDs that are not present in the cluster.
- All Kafka CRs use `apiVersion: kafka.strimzi.io/v1beta2`.
- Kafka CRs are applied with `kubectl apply`, **not** through Helm. They live in `k8s/` outside the Helm chart.

## Cluster Topology

- Single KRaft broker (no ZooKeeper): `onlinestore-kafka-kafka-pool-0`
- Operator namespace: `strimzi` (watches `onlinestore` namespace)
- Cluster namespace: `onlinestore`
- Bootstrap: `onlinestore-kafka-kafka-bootstrap:9092` (plain) / `:9093` (TLS)
- Replication factor: 1 (dev/test — not suitable for production)

## Topics

Defined in `k8s/kafka-topics.yaml` (managed by Entity Operator):
- `auth.replication`
- `shops.replication`
- `users.replication`

When adding a topic: add a `KafkaTopic` CR to `kafka-topics.yaml` and add the topic string to `.Values.appKafka.topics` in `values.yaml`.

## Namespace Termination Pitfall

If the `onlinestore` namespace gets stuck in `Terminating`, it is usually caused by KafkaTopic finalizers. Remove them:
```bash
kubectl patch kafkatopic <name> -n onlinestore -p '{"metadata":{"finalizers":[]}}' --type=merge
```
