#!/bin/bash

DEFAULT_FILE="./jobs/my_job.py"

if [ -z "$1" ]; then
    FILE="$DEFAULT_FILE"
    echo "No file provided. Using default: $FILE"
else
    FILE="$1"
fi

if [ -f "$FILE" ]; then
    FILENAME=$(basename "$FILE")
    docker cp $FILE spark-master:/tmp/$FILENAME
    docker exec -it spark-master /spark/bin/spark-submit --packages com.datastax.spark:spark-cassandra-connector_2.12:3.0.0 /tmp/$FILENAME
else
    echo "File does not exist: $FILE"
fi
