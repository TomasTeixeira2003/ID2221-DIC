#!/bin/bash
set -e

NAMESPACE="default"

echo "🧹 Cleaning up data pipeline in namespace '$NAMESPACE'..."

# Delete Spark job and ConfigMap
#kubectl delete sparkapplication --all --namespace $NAMESPACE --ignore-not-found
#kubectl delete configmap spark-job-script --namespace $NAMESPACE --ignore-not-found

# Delete Cassandra schema Job
kubectl delete job cassandra-init --namespace $NAMESPACE --ignore-not-found

# Delete Deployments
kubectl delete deployment superset --namespace $NAMESPACE --ignore-not-found
kubectl delete deployment spark-operator --namespace $NAMESPACE --ignore-not-found
kubectl delete validatingwebhookconfiguration spark-operator-webhook -n default --ignore-not-found
kubectl delete mutatingwebhookconfiguration spark-operator-webhook -n default --ignore-not-found
kubectl delete rolebinding spark-operator-controller -n default --ignore-not-found
kubectl delete rolebinding spark-operator-webhook -n default --ignore-not-found
kubectl delete rolebinding spark-operator-spark -n default --ignore-not-found
kubectl delete role spark-operator-controller -n default --ignore-not-found
kubectl delete role spark-operator-webhook -n default --ignore-not-found
kubectl delete role spark-operator-spark -n default --ignore-not-found
kubectl delete clusterrole spark-operator-role --ignore-not-found
kubectl delete clusterrole spark-operator-webhook --ignore-not-found
kubectl delete clusterrole spark-operator-controller --ignore-not-found
kubectl delete clusterrolebinding spark-operator-rolebinding --ignore-not-found
kubectl delete role spark-operator-controller -n default --ignore-not-found
helm uninstall spark-operator -n default --ignore-not-found
kubectl delete clusterrolebinding spark-operator-controller --ignore-not-found
kubectl delete serviceaccount spark --ignore-not-found
kubectl delete serviceaccount spark-operator-spark -n default --ignore-not-found

# Delete StatefulSets
kubectl delete statefulset hdfs-namenode --namespace $NAMESPACE --ignore-not-found
kubectl delete statefulset hdfs-datanode --namespace $NAMESPACE --ignore-not-found
kubectl delete statefulset cassandra --namespace $NAMESPACE --ignore-not-found

# Delete Services
kubectl delete svc superset --namespace $NAMESPACE --ignore-not-found
kubectl delete svc cassandra --namespace $NAMESPACE --ignore-not-found
kubectl delete svc -l app=hdfs-namenode --namespace $NAMESPACE --ignore-not-found
kubectl delete svc -l app=hdfs-datanode --namespace $NAMESPACE --ignore-not-found

# Delete namespace
#kubectl delete namespace $NAMESPACE --ignore-not-found
kubectl delete namespace spark-operator --ignore-not-found

echo "✅ Cleanup complete!"