# Kubernetes Data Pipeline Deployment

This folder contains a Bash script to deploy a data pipeline on Kubernetes, including HDFS, Cassandra, Spark, Trino, PostgreSQL, and Grafana. It also executes all the necessary steps to run the default spark job and import our Grafana dashboard.

---

## Prerequisites

Before running the deployment script, ensure you have the following installed and configured:

### 1. **Kubernetes Cluster**
- A running Kubernetes cluster (e.g., Minikube, kind, or cloud-based).
- `kubectl` configured to access your cluster.
- Enough Resources to run the cluster (Recommended 12GB RAM on the cluster - may work with less but I had problems with Cassandra crashing)

### 2. **Helm**
- Helm 3 installed.
- Access to the following repositories:
  - Bitnami: `https://charts.bitnami.com/bitnami`
  - Grafana: `https://grafana.github.io/helm-charts`
  - Spark Operator: `https://kubeflow.github.io/spark-operator`
  - Trino: `https://trinodb.github.io/charts`

## Deployment Instructions

### 1. Run the bootstrap script
```bash
./bootstrap_pipeline.sh
```

### 2. When everything finishes executing you can access Grafana on http://localhost:32000

### The password is admin/admin
### You can find our data visualization under Dashboards / Swedish House Prices

## Secondary scripts

### We also include some useful scripts

### 1. cleanup.sh -- Deletes all kubernetes related data.
### 2. shutdown.sh -- Stops all active pods.
### 3. startup.sh -- Starts all stopped pods.
### 4. run_manual_job.sh -- Can be used to run spark jobs manually. Specify a filepath as an argument, otherwise the default job file ./jobs/my_job.py will be used.