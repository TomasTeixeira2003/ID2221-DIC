#!/bin/bash
set -e

# === Configuration ===
NAMESPACE="default"

echo "🛑 Stopping all components in namespace '$NAMESPACE'..."

# === 1️⃣ Scale Deployments down ===
DEPLOYMENTS=$(kubectl get deployments -n $NAMESPACE -o name 2>/dev/null || true)
if [[ -n "$DEPLOYMENTS" ]]; then
  echo "Scaling deployments to 0 replicas..."
  for DEPLOY in $DEPLOYMENTS; do
    kubectl scale --replicas=0 -n $NAMESPACE $DEPLOY || true
  done
else
  echo "No deployments found in namespace $NAMESPACE"
fi

# === 2️⃣ Scale StatefulSets down ===
STATEFULSETS=$(kubectl get statefulsets -n $NAMESPACE -o name 2>/dev/null || true)
if [[ -n "$STATEFULSETS" ]]; then
  echo "Scaling statefulsets to 0 replicas..."
  for STS in $STATEFULSETS; do
    kubectl scale --replicas=0 -n $NAMESPACE $STS || true
  done
else
  echo "No statefulsets found in namespace $NAMESPACE"
fi

# === 3️⃣ Stop Spark jobs ===
SPARK_APPS=$(kubectl get sparkapplications -n $NAMESPACE -o name 2>/dev/null || true)
if [[ -n "$SPARK_APPS" ]]; then
  echo "Stopping Spark applications..."
  for APP in $SPARK_APPS; do
    kubectl patch $APP -n $NAMESPACE --type=merge -p '{"spec":{"suspend":true}}' || true
  done
else
  echo "No Spark applications found in namespace $NAMESPACE"
fi

# === 4️⃣ Verify all pods are stopped ===
echo "Waiting for pods to terminate..."
for i in {1..30}; do
  PODS=$(kubectl get pods -n $NAMESPACE --no-headers 2>/dev/null | grep -v "Completed" || true)
  if [[ -z "$PODS" ]]; then
    echo "✅ All pods stopped."
    exit 0
  fi
  echo "⏳ Pods still running..."
  sleep 5
done

echo "⚠️ Some pods are still running after timeout. Check manually with:"
echo "   kubectl get pods -n $NAMESPACE"