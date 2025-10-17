#!/bin/bash
set -e

NAMESPACE="default"
SERVICE_ACCOUNT="spark"
SPARK_JOB_FILE="./jobs/my_job.py"
CONFIGMAP_NAME="spark-job-script"
SPARK_APP_NAME="hdfs-to-cassandra"
HDFS_INPUT_DIR="/project/models"
POSTGRES_RELEASE="grafana-postgres"
GRAFANA_RELEASE="grafana"
POSTGRES_PASSWORD="grafana"
TRINO_RELEASE="trino"
CASSANDRA_SERVICE="cassandra"
CASSANDRA_PORT="9042"

echo "Starting Kubernetes data pipeline in namespace: $NAMESPACE"

kubectl get ns $NAMESPACE >/dev/null 2>&1 || kubectl create ns $NAMESPACE
kubectl config set-context --current --namespace=$NAMESPACE

kubectl apply -f hdfs-namenode.yaml
kubectl apply -f hdfs-datanode.yaml
kubectl apply -f cassandra.yaml

helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

echo "Installing PostgreSQL for Grafana"
helm install $POSTGRES_RELEASE bitnami/postgresql \
  --namespace $NAMESPACE \
  --set auth.username=grafana \
  --set auth.password=$POSTGRES_PASSWORD \
  --set auth.database=grafana \
  --set primary.persistence.size=1Gi \
  --wait

kubectl create configmap grafana-dashboards \
--from-file=property_scores.json=../common/grafana/dashboards/property_scores.json \
-n $NAMESPACE

echo "Installing Grafana"
helm upgrade --install $GRAFANA_RELEASE grafana/grafana \
  --namespace $NAMESPACE \
  --create-namespace \
  --set grafana.ini."database".type=postgres \
  --set grafana.ini."database".host="grafana-postgres:5432" \
  --set grafana.ini."database".name=grafana \
  --set grafana.ini."database".user=grafana \
  --set grafana.ini."database".password=$POSTGRES_PASSWORD \
  --set assertNoLeakedSecrets=false \
  -f grafana-values.yaml \
  --wait

echo
echo "Grafana deployed successfully in namespace '$NAMESPACE'!"
echo "To access Grafana, run:"
echo "  kubectl get svc $GRAFANA_RELEASE -n $NAMESPACE"
echo
echo "  Username: admin"
echo "  Password: admin"
echo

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

helm repo add spark-operator https://kubeflow.github.io/spark-operator
helm repo update
helm upgrade --install spark-operator spark-operator/spark-operator \
  --namespace $NAMESPACE \
  --create-namespace \
  --set webhook.enable=true \
  --set sparkJobNamespace=$NAMESPACE \
  --set rbac.create=true

kubectl wait --for=condition=Ready pod -l app=hdfs-namenode --timeout=180s
kubectl wait --for=condition=Ready pod -l app=hdfs-datanode --timeout=180s
kubectl wait --for=condition=Ready pod -l app=cassandra --timeout=180s

CASSANDRA_POD=$(kubectl get pods -l app=cassandra -o jsonpath="{.items[0].metadata.name}")
until kubectl exec -i $CASSANDRA_POD -- cqlsh -e "describe keyspaces" >/dev/null 2>&1; do
    echo "Cassandra not ready. Sleeping 5s..."
    sleep 5
done

kubectl cp ../common/cassandra-init/init.cql $CASSANDRA_POD:/tmp/init.cql
kubectl exec -i $CASSANDRA_POD -- cqlsh -f /tmp/init.cql

helm repo add trino https://trinodb.github.io/charts
helm repo update

echo "Installing Trino with Cassandra connector"
helm install $TRINO_RELEASE trino/trino -f trino-values.yaml --namespace $NAMESPACE --wait
kubectl scale deployment $TRINO_RELEASE-worker --replicas=1 -n $NAMESPACE

HDFS_POD=$(kubectl get pod -l app=hdfs-namenode -o jsonpath="{.items[0].metadata.name}")
kubectl cp ../common/SwedenHousingPrices.csv $HDFS_POD:/tmp/SwedenHousingPrices.csv

kubectl exec -i $HDFS_POD -- hdfs dfs -mkdir -p $HDFS_INPUT_DIR
kubectl exec -i $HDFS_POD -- hdfs dfs -put -f /tmp/SwedenHousingPrices.csv $HDFS_INPUT_DIR

if [[ -f "$SPARK_JOB_FILE" ]]; then
    kubectl create configmap $CONFIGMAP_NAME \
      --from-file=my_job.py="$SPARK_JOB_FILE" \
      -n $NAMESPACE \
      --dry-run=client -o yaml | kubectl apply -f -
else
    echo "Spark job file $SPARK_JOB_FILE not found."
    exit 1
fi

kubectl apply -f spark-job.yaml

echo "Waiting for Spark driver pod..."
while true; do
    DRIVER_POD=$(kubectl get pods -n $NAMESPACE -l sparkoperator.k8s.io/app-name=$SPARK_APP_NAME -o jsonpath="{.items[0].metadata.name}" 2>/dev/null || echo "")
    if [[ -n "$DRIVER_POD" ]]; then
        echo "Driver pod created: $DRIVER_POD"
        break
    fi
    sleep 5
done