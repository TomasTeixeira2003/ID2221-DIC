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

# === 2️⃣ Deploy HDFS, Cassandra, Superset ===
kubectl apply -f hdfs-namenode.yaml
kubectl apply -f hdfs-datanode.yaml
kubectl apply -f cassandra.yaml
kubectl apply -f superset.yaml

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

# === 1️⃣1️⃣ Stream driver logs ===
kubectl logs -n $NAMESPACE -f $DRIVER_POD