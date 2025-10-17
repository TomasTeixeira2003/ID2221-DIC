#!/bin/bash
set -e

NAMESPACE="default"

echo "Cleaning up data pipeline in namespace '$NAMESPACE'..."

kubectl delete job cassandra-init --namespace $NAMESPACE --ignore-not-found
kubectl delete deployment spark-operator --namespace $NAMESPACE --ignore-not-found
kubectl delete validatingwebhookconfiguration spark-operator-webhook -n $NAMESPACE --ignore-not-found
kubectl delete mutatingwebhookconfiguration spark-operator-webhook -n $NAMESPACE --ignore-not-found
kubectl delete rolebinding spark-operator-controller -n $NAMESPACE --ignore-not-found
kubectl delete rolebinding spark-operator-webhook -n $NAMESPACE --ignore-not-found
kubectl delete rolebinding spark-operator-spark -n $NAMESPACE --ignore-not-found
kubectl delete role spark-operator-controller -n $NAMESPACE --ignore-not-found
kubectl delete role spark-operator-webhook -n $NAMESPACE --ignore-not-found
kubectl delete role spark-operator-spark -n $NAMESPACE --ignore-not-found
kubectl delete clusterrole spark-operator-role -n $NAMESPACE --ignore-not-found
kubectl delete clusterrole spark-operator-webhook -n $NAMESPACE --ignore-not-found
kubectl delete clusterrole spark-operator-controller -n $NAMESPACE --ignore-not-found
kubectl delete clusterrolebinding spark-operator-rolebinding -n $NAMESPACE --ignore-not-found
kubectl delete clusterrolebinding spark-operator-controller -n $NAMESPACE --ignore-not-found
kubectl delete serviceaccount spark -n $NAMESPACE --ignore-not-found
kubectl delete serviceaccount spark-operator-spark -n $NAMESPACE --ignore-not-found
helm uninstall spark-operator -n $NAMESPACE --ignore-not-found
kubectl delete sparkapplication hdfs-to-cassandra -n $NAMESPACE --ignore-not-found
kubectl delete statefulset hdfs-namenode --namespace $NAMESPACE --ignore-not-found
kubectl delete statefulset hdfs-datanode --namespace $NAMESPACE --ignore-not-found
kubectl delete statefulset cassandra --namespace $NAMESPACE --ignore-not-found
kubectl delete pvc -l app=cassandra --namespace $NAMESPACE --ignore-not-found
kubectl delete svc cassandra --namespace $NAMESPACE --ignore-not-found
kubectl delete svc -l app=hdfs-namenode --namespace $NAMESPACE --ignore-not-found
kubectl delete svc -l app=hdfs-datanode --namespace $NAMESPACE --ignore-not-found
helm uninstall trino -n $NAMESPACE --ignore-not-found
helm uninstall metabase-postgres -n $NAMESPACE --ignore-not-found
kubectl delete deployment metabase -n $NAMESPACE --ignore-not-found
kubectl delete pvc data-metabase-postgres-postgresql-0 -n $NAMESPACE --ignore-not-found
helm uninstall grafana -n $NAMESPACE --ignore-not-found
helm uninstall grafana-postgres -n $NAMESPACE --ignore-not-found
kubectl delete pvc -l app.kubernetes.io/instance=grafana --namespace $NAMESPACE --ignore-not-found
kubectl delete pvc -l app.kubernetes.io/instance=grafana-postgres --namespace $NAMESPACE --ignore-not-found
kubectl delete configmap grafana-dashboards --namespace $NAMESPACE --ignore-not-found
kubectl delete configmap -l app.kubernetes.io/name=grafana --namespace $NAMESPACE --ignore-not-found
kubectl delete configmap spark-job-script --namespace $NAMESPACE --ignore-not-found
kubectl delete secret -l app.kubernetes.io/name=grafana --namespace $NAMESPACE --ignore-not-found
kubectl delete secret spark-operator-webhook-certs --namespace $NAMESPACE --ignore-not-found
kubectl delete namespace spark-operator --ignore-not-found

echo "Cleanup complete!"