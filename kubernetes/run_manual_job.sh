#!/bin/bash

DEFAULT_FILE="./jobs/my_job.py"
CONFIGMAP_NAME="spark-job-script"
SPARK_APP_NAME="hdfs-to-cassandra"

if [ -z "$1" ]; then
    FILE="$DEFAULT_FILE"
    echo "No file provided. Using default: $FILE"
else
    FILE="$1"
fi

if [ -f "$FILE" ]; then
    kubectl delete configmap $CONFIGMAP_NAME -n default --ignore-not-found
    kubectl delete sparkapplication $SPARK_APP_NAME -n default --ignore-not-found
    kubectl create configmap $CONFIGMAP_NAME \
        --from-file=my_job.py="$FILE" \
        -n default \
        --dry-run=client -o yaml | kubectl apply -f -
    kubectl apply -f spark-job.yaml
else
    echo "File does not exist: $FILE"
fi
