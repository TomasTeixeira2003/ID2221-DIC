#!/bin/bash
set -e

# === Configuration ===
NAMESPACE="default"
REPLICAS=1   # Change this if you want more replicas when restarting

echo "🚀 Starting all components in namespace '$NAMESPACE'..."

# === 1️⃣ Scale Deployments up ===
DEPLOYMENTS=$(kubectl get deployments -n $NAMESPACE -o name 2>/dev/null || true)
if [[ -n "$DEPLOYMENTS" ]]; then
  echo "Scaling deployments to $REPLICAS replicas..."
  for DEPLOY in $DEPLOYMENTS; do
    kubectl scale --replicas=$REPLICAS -n $NAMESPACE $DEPLOY || true
  done
else
  echo "No deployments found in namespace $NAMESPACE"
fi

# === 2️⃣ Scale StatefulSets up ===
STATEFULSETS=$(kubectl get statefulsets -n $NAMESPACE -o name 2>/dev/null || true)
if [[ -n "$STATEFULSETS" ]]; then
  echo "Scaling statefulsets to $REPLICAS replicas..."
  for STS in $STATEFULSETS; do
    kubectl scale --replicas=$REPLICAS -n $NAMESPACE $STS || true
  done
else
  echo "No statefulsets found in namespace $NAMESPACE"
fi

echo "✅ All components in namespace '$NAMESPACE' are started!"