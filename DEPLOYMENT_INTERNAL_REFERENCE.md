Deploying OnlineStore to Kubernetes...

Create a new cluster:

    az aks create --resource-group online-store-rg --name online-store-cluster --node-count 3 --node-vm-size Standard_E2ds_v4 --generate-ssh-keys --enable-workload-identity --enable-oidc-issuer --location uksouth

it takes 3-5 minutes

Check result:
    az aks list -o table                                                                                                                  
    Name                  Location    ResourceGroup    KubernetesVersion    CurrentKubernetesVersion    ProvisioningState    Fqdn
    --------------------  ----------  ---------------  -------------------  --------------------------  -------------------  ----------------------------------------------------------------
    online-store-cluster  uksouth     online-store-rg  1.32                 1.32.5                      Succeeded            online-sto-online-store-rg-4040b8-9umq75wf.hcp.uksouth.azmk8s.io

Connect to cluster:
    az account set --subscription 4040b8d1-851c-4122-9c07-159fc13d1ad2
    az aks get-credentials --resource-group online-store-rg --name online-store-cluster --overwrite-existing

Create namespace:
    kubectl create namespace onlinestore
    or
    kubectl apply -f k8s/namespace.yaml

Check result:
    kubectl get namespaces
    NAME              STATUS   AGE
    default           Active   57m
    kube-node-lease   Active   57m
    kube-public       Active   57m
    kube-system       Active   57m
    onlinestore       Active   13s
    projectcontour    Active   14m

Add ingress Controller Contour
    # Install Contour using official manifests (most reliable approach)
    kubectl apply -f https://projectcontour.io/quickstart/contour.yaml
    
    # Alternative: Add Bitnami repo for other charts
    helm repo add bitnami https://charts.bitnami.com/bitnami
    helm repo update

Create GHCR authentication for Kubernetes:
    Create a classic GitHub PAT with read:packages only and authorize it for store-engine SSO if required.
    Enter the token securely in the local shell. Never place it in this file.
    kubectl -n onlinestore create secret docker-registry ghcr-secret \
        --docker-server=ghcr.io \
        --docker-username=<github-username> \
        --docker-password=<token-from-secure-local-input> \
        --dry-run=client -o yaml | kubectl apply -f -

    # Legacy ACR rollback commands are intentionally not reproduced here.

helm install onlinestore ./ --namespace onlinestore --set image.registry=ghcr.io/store-engine -f image-tags.yaml
helm install onlinestore ./ --namespace onlinestore --create-namespace --set image.registry=ghcr.io/store-engine -f image-tags.yaml --set namespace.create=false

# If infrastructure pods hit ImagePullBackOff, use stable infra images override
# The file helm/values-stable-infra.yaml pins Bitnami images to stable major/minor tracks
helm upgrade onlinestore ./ --namespace onlinestore --set image.registry=ghcr.io/store-engine -f image-tags.yaml -f values-stable-infra.yaml --timeout=10m

Update the Helm release
    helm upgrade onlinestore ./ --namespace onlinestore --set image.registry=ghcr.io/store-engine
    # With stable infra images override
    helm upgrade onlinestore ./ --namespace onlinestore --set image.registry=ghcr.io/store-engine -f values-stable-infra.yaml

Skip it
        Creating ConfigMap and Secrets...
            kubectl apply -f k8s/configmap.yaml
            kubectl apply -f k8s/secrets.yaml

        Creating Storage...
            kubectl apply -f k8s/storage.yaml

        Deploying infrastructure services...
            kubectl apply -f k8s/postgres.yaml
            kubectl apply -f k8s/redis.yaml
            kubectl apply -f k8s/kafka.yaml

cd helm
helm dependency update

helm install onlinestore ./ --namespace onlinestore --set image.registry=ghcr.io/store-engine

# Strimzi Kafka Operator Setup (required for Kafka functionality)

Install Strimzi operator (version 0.48.0 - pinned for CRD compatibility):
    # Create namespace for operator
    kubectl create namespace strimzi
    
    # Add Helm repo
    helm repo add strimzi https://strimzi.io/charts
    helm repo update
    
    # Install operator (watches onlinestore namespace)
    helm install strimzi-kafka-operator strimzi/strimzi-kafka-operator --version 0.48.0 --namespace strimzi --set watchNamespaces[0]=onlinestore --wait --timeout 5m
    
    # Apply Kafka cluster (KRaft mode, no ZooKeeper)
    kubectl apply -f k8s/strimzi-kafka.yaml
    
    # Wait for cluster readiness
    kubectl wait --for=condition=Ready kafka/onlinestore-kafka -n onlinestore --timeout=5m

Verify Strimzi installation:
    # Check operator pod
    kubectl get pods -n strimzi
    
    # Check Kafka broker and entity operator (PowerShell)
    kubectl get pods -n onlinestore | Select-String kafka
    
    # Verify bootstrap service (PowerShell)
    kubectl get svc -n onlinestore | Select-String kafka-bootstrap
    
Expected output:
    onlinestore-kafka-kafka-pool-0                      1/1     Running
    onlinestore-kafka-entity-operator-*                 2/2     Running
    onlinestore-kafka-kafka-bootstrap   ClusterIP   ...   9092/TCP

Create permanent Kafka topics:
    Kafka topics are managed by Strimzi TopicOperator via KafkaTopic CRs.
    Create permanent topics that persist across cluster upgrades:
    
    kubectl apply -f k8s/kafka-topics.yaml
    
    This creates three required topics:
    - auth.replication (1 partition, 1 replica)
    - shops.replication (1 partition, 1 replica)
    - users.replication (1 partition, 1 replica)
    
    Verify topics are ready:
    kubectl get kafkatopic -n onlinestore
    
    Expected output:
    NAME                CLUSTER             PARTITIONS   REPLICATION FACTOR   READY
    auth-replication    onlinestore-kafka   1            1                    True
    shops-replication   onlinestore-kafka   1            1                    True
    users-replication   onlinestore-kafka   1            1                    True
    
    Note: Topics defined in values.yaml appKafka.topics are configuration only.
    KafkaTopic CRs in k8s/kafka-topics.yaml are the actual persistent topic definitions.


Important notes:
    - Operator version 0.48.0 matches cluster CRD versions (v1beta2)
    - DO NOT upgrade to 0.49.0+ without first applying new CRDs with v1 support
    - Kafka bootstrap endpoint: onlinestore-kafka-kafka-bootstrap:9092
    - See STRIMZI-SETUP.md for troubleshooting and upgrade path


When updating Chart.yaml versions:
    1. Edit helm/Chart.yaml dependencies
    2. Run: helm repo update
    3. Run: helm dependency update
    4. Commit updated Chart.lock file

to update after changes (ALWAYS use image-tags.yaml):
    helm upgrade onlinestore ./ --namespace onlinestore --set image.registry=ghcr.io/store-engine -f image-tags.yaml

to update with specific image tags (overrides image-tags.yaml):
    helm upgrade onlinestore ./ --namespace onlinestore --set image.registry=ghcr.io/store-engine -f image-tags.yaml --set imageTags.authService=latest --set imageTags.productService=latest

to update legacy way (set individual service tags directly):
    helm upgrade onlinestore ./ --namespace onlinestore --set image.registry=ghcr.io/store-engine --set services.authService.image.tag=latest --set services.productService.image.tag=latest

Resource Optimization Applied:
- Reduced CPU requests by 76% (from 500m to 120m total)
- Reduced memory requests by 64% (from 1408Mi to 512Mi total)
- Reduced CPU limits by 59% (from 2700m to 1100m total)  
- Reduced memory limits by 70% (from 2560Mi to 768Mi total)
- Based on actual usage analysis - services were dramatically over-provisioned

# Standard deployment 
    helm upgrade onlinestore ./ --namespace onlinestore --set image.registry=ghcr.io/store-engine -f image-tags.yaml

# Standard deployment with optimized resources
    helm upgrade onlinestore ./ --namespace onlinestore --set image.registry=ghcr.io/store-engine -f image-tags.yaml -f values-optimized.yaml

# Standard deployment with stable infra images (recommended if Bitnami tags disappear)
    helm upgrade onlinestore ./ --namespace onlinestore --set image.registry=ghcr.io/store-engine -f image-tags.yaml -f values-stable-infra.yaml

# Production deployment (if needed)
    helm upgrade onlinestore ./ --namespace onlinestore --set image.registry=ghcr.io/store-engine -f image-tags.yaml -f values-production.yaml





Troubleshooting Kafdrop connection issues:
    If Kafdrop shows CrashLoopBackOff with "No resolvable bootstrap urls":
    1. Verify values.yaml has correct broker:
       appKafka:
         brokers: "onlinestore-kafka-kafka-bootstrap:9092"
    2. Restart Kafdrop after Kafka is ready:
       kubectl rollout restart deployment/kafdrop-deployment -n onlinestore

Troubleshooting entity operator CrashLoopBackOff:
    If entity-operator pod crashes with "404 Not Found" for kafkatopics/kafkausers:
    1. Check CRD versions:
       kubectl get crd kafkatopics.kafka.strimzi.io -o jsonpath="{.spec.versions[*].name}"
    2. If only v1beta2/v1beta1/v1alpha1 present, ensure operator is 0.48.0:
       helm list -n strimzi
    3. Downgrade if needed:
       helm uninstall strimzi-kafka-operator -n strimzi
       helm install strimzi-kafka-operator strimzi/strimzi-kafka-operator --version 0.48.0 --namespace strimzi --set watchNamespaces[0]=onlinestore

If namespace 'onlinestore' is stuck Terminating (Strimzi finalizers):
     # List remaining KafkaTopics
     kubectl get kafkatopic -n onlinestore

     # Remove topic finalizers safely (preserves other resources)
     kubectl get kafkatopic -n onlinestore -o name | \
        xargs -I{} kubectl patch {} -n onlinestore --type=merge -p '{"metadata":{"finalizers":[]}}'

     # Delete the KafkaTopics after finalizers are cleared
     kubectl delete kafkatopic --all -n onlinestore

     # Re-check namespace phase
     kubectl get ns onlinestore -o jsonpath='{.status.phase}'

     # If still Terminating due to other resources, identify them
     kubectl get all -n onlinestore
     kubectl api-resources --verbs=list --namespaced -o name | \
        xargs -n 1 kubectl get -n onlinestore --ignore-not-found