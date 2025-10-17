# Docker Compose Data Pipeline Deployment

This folder contains a Docker Compose setup to deploy a complete data pipeline, including **HDFS, Cassandra, Jupyter Notebooks, Spark, Trino, PostgreSQL, and Grafana**. The setup also imports the Grafana dashboard for Swedish house prices.

---

## Prerequisites

Before running the Docker Compose deployment, make sure you have the following installed:

### 1. Docker
- Docker Engine installed.
- Docker Compose.

### 2. Open up port 7000 cause cassandra doesn't work without it with this config

## Deployment Instructions

### 1. Build and start the services
Run the following command to start all containers:

```bash
docker compose up -d
```

### 2. Run the setup script.

```bash
./setup.sh
```

### 3. Run the Spark job

```bash
./run_manual_job.sh
```

### Alternatively you can open the Jupyter notebook by opening the link with the token that is printed in the logs and run the work/read_from_hdfs_write_to_cassandra.ipynb notebook

```bash
docker compose logs jupyter
```

### You can access Grafana on http://localhost:3000

### The password is admin/admin
### You can find our data visualization under Dashboards / Swedish House Prices

### To clean up you can stop the containers and delete all the associated volumes

```bash
docker compose down
```