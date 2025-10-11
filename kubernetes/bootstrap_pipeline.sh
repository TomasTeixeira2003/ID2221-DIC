#!/bin/bash
set -e

# === Variables ===
NAMESPACE="default"
SERVICE_ACCOUNT="spark"
SPARK_JOB_FILE="./jobs/my_job.py"
CONFIGMAP_NAME="spark-job-script"
SPARK_APP_NAME="hdfs-to-cassandra"
HDFS_INPUT_DIR="/project/models"

echo "🚀 Starting full bootstrap of Kubernetes data pipeline in namespace: $NAMESPACE"

# === 1️⃣ Create namespace (if it doesn't exist) ===
kubectl get ns $NAMESPACE >/dev/null 2>&1 || kubectl create ns $NAMESPACE
kubectl config set-context --current --namespace=$NAMESPACE

# === 2️⃣ Deploy HDFS, Cassandra ===
kubectl apply -f hdfs-namenode.yaml
kubectl apply -f hdfs-datanode.yaml
kubectl apply -f cassandra.yaml


POSTGRES_RELEASE="metabase-postgres"
METABASE_RELEASE="metabase"
POSTGRES_PASSWORD="metabase"

echo "🔹 Using namespace: $NAMESPACE"

# === Add Helm repo ===
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update

# === Deploy PostgreSQL (for Metabase metadata) ===
echo "🔹 Installing PostgreSQL for Metabase"
helm install $POSTGRES_RELEASE bitnami/postgresql \
  --namespace $NAMESPACE \
  --set auth.username=metabase \
  --set auth.password=$POSTGRES_PASSWORD \
  --set auth.database=metabase \
  --set primary.persistence.size=1Gi \
  --wait

# === Deploy Metabase ===
echo "🔹 Creating Metabase Deployment YAML"
cat <<EOF | kubectl apply -n $NAMESPACE -f -
apiVersion: v1
kind: Service
metadata:
  name: metabase
spec:
  selector:
    app: metabase
  ports:
    - port: 3000
      targetPort: 3000
      protocol: TCP
  type: NodePort
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: metabase
spec:
  replicas: 1
  selector:
    matchLabels:
      app: metabase
  template:
    metadata:
      labels:
        app: metabase
    spec:
      containers:
      - name: metabase
        image: metabase/metabase:latest
        ports:
        - containerPort: 3000
        env:
        - name: MB_DB_TYPE
          value: "postgres"
        - name: MB_DB_DBNAME
          value: "metabase"
        - name: MB_DB_PORT
          value: "5432"
        - name: MB_DB_USER
          value: "metabase"
        - name: MB_DB_PASS
          value: "${POSTGRES_PASSWORD}"
        - name: MB_DB_HOST
          value: "${POSTGRES_RELEASE}-postgresql"
EOF

# === Wait for Metabase to start ===
echo "🔹 Waiting for Metabase pod to be ready..."
kubectl rollout status deployment/$METABASE_RELEASE -n $NAMESPACE --timeout=120s

echo
echo "✅ Metabase deployed successfully in namespace '$NAMESPACE'!"
echo "🌐 To access Metabase, run:"
echo "  kubectl get svc metabase -n $NAMESPACE"
echo
echo "Default admin setup will be prompted on first login at:"
echo "  http://<NodeIP>:<NodePort>"
echo
echo "📦 PostgreSQL password: ${POSTGRES_PASSWORD}"

# === 3️⃣ Create Spark service account and RBAC ===
kubectl apply -f - <<EOF
apiVersion: v1
kind: ServiceAccount
metadata:
  name: $SERVICE_ACCOUNT
  namespace: $NAMESPACE
EOF

kubectl apply -f - <<EOF
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: spark-operator-role
rules:
- apiGroups: [""]
  resources: ["pods","services","configmaps","secrets","events"]
  verbs: ["create","get","list","watch","update","patch","delete"]
- apiGroups: ["coordination.k8s.io"]
  resources: ["leases"]
  verbs: ["create","get","list","watch","update","patch","delete"]
- apiGroups: ["sparkoperator.k8s.io"]
  resources: ["sparkapplications","scheduledsparkapplications"]
  verbs: ["*"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: spark-operator-rolebinding
subjects:
- kind: ServiceAccount
  name: spark-operator-controller
  namespace: $NAMESPACE
roleRef:
  kind: ClusterRole
  name: spark-operator-role
  apiGroup: rbac.authorization.k8s.io
EOF

# === 4️⃣ Install Spark Operator via Helm ===
helm repo add spark-operator https://kubeflow.github.io/spark-operator
helm repo update
helm upgrade --install spark-operator spark-operator/spark-operator \
  --namespace $NAMESPACE \
  --create-namespace \
  --set webhook.enable=true \
  --set sparkJobNamespace=$NAMESPACE \
  --set rbac.create=true

# === 5️⃣ Wait for HDFS and Cassandra pods ===
kubectl wait --for=condition=Ready pod -l app=hdfs-namenode --timeout=180s
kubectl wait --for=condition=Ready pod -l app=hdfs-datanode --timeout=180s
kubectl wait --for=condition=Ready pod -l app=cassandra --timeout=180s

# === 6️⃣ Initialize Cassandra schema ===
CASSANDRA_POD=$(kubectl get pods -l app=cassandra -o jsonpath="{.items[0].metadata.name}")
until kubectl exec -i $CASSANDRA_POD -- cqlsh -e "describe keyspaces" >/dev/null 2>&1; do
    echo "Cassandra not ready. Sleeping 5s..."
    sleep 5
done

kubectl exec -i $CASSANDRA_POD -- cqlsh -e "CREATE KEYSPACE IF NOT EXISTS dataintensivecomputing WITH replication = {'class':'SimpleStrategy','replication_factor':1};"
kubectl exec -i $CASSANDRA_POD -- cqlsh -e "CREATE TABLE IF NOT EXISTS dataintensivecomputing.partners (id UUID PRIMARY KEY, name TEXT, surname TEXT, country TEXT);"


TRINO_RELEASE="trino"
CASSANDRA_SERVICE="cassandra"  # change this if your Cassandra service has another name
CASSANDRA_PORT="9042"

echo "🔹 Using namespace: $NAMESPACE"

# === Add Helm repo ===
helm repo add trino https://trinodb.github.io/charts
helm repo update

# === Deploy Trino ===
echo "🔹 Installing Trino with Cassandra connector"
helm install $TRINO_RELEASE trino/trino -f trino-values.yaml --namespace $NAMESPACE --wait

echo
echo "✅ Trino deployed successfully in namespace '$NAMESPACE'!"
echo "🌐 To access Trino (JDBC/HTTP):"
echo "  kubectl get svc trino -n $NAMESPACE"
echo
echo "🪶 JDBC connection string for Metabase or Superset:"
echo "  trino://user@trino:8080/cassandra"
echo
echo "💡 Example Metabase configuration:"
echo "  Database type: Trino"
echo "  Host: trino"
echo "  Port: 8080"
echo "  Catalog: cassandra"
echo "  Schema: <your_keyspace>"

kubectl scale deployment $TRINO_RELEASE-worker --replicas=1 -n $NAMESPACE

# === 7️⃣ Upload sample data to HDFS ===
HDFS_POD=$(kubectl get pod -l app=hdfs-namenode -o jsonpath="{.items[0].metadata.name}")
kubectl cp ./test.csv $HDFS_POD:/tmp/test.csv
kubectl exec -i $HDFS_POD -- hdfs dfs -mkdir -p $HDFS_INPUT_DIR
kubectl exec -i $HDFS_POD -- hdfs dfs -put -f /tmp/test.csv $HDFS_INPUT_DIR

# === 8️⃣ Create ConfigMap for Spark job ===
if [[ -f "$SPARK_JOB_FILE" ]]; then
    kubectl create configmap $CONFIGMAP_NAME \
      --from-file=my_job.py="$SPARK_JOB_FILE" \
      -n $NAMESPACE \
      --dry-run=client -o yaml | kubectl apply -f -
else
    echo "⚠️ Spark job file $SPARK_JOB_FILE not found."
    exit 1
fi

# === 9️⃣ Apply SparkApplication ===
kubectl apply -f spark-job.yaml

# === 🔟 Wait for Spark Driver pod ===
echo "Waiting for Spark driver pod..."
while true; do
    DRIVER_POD=$(kubectl get pods -n $NAMESPACE -l sparkoperator.k8s.io/app-name=$SPARK_APP_NAME -o jsonpath="{.items[0].metadata.name}" 2>/dev/null || echo "")
    if [[ -n "$DRIVER_POD" ]]; then
        echo "Driver pod created: $DRIVER_POD"
        break
    fi
    sleep 5
done