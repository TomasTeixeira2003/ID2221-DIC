## Open up port 7000 cause cassandra doesn't work without it with this config

## Run the script after every service is up to copy the test file to hdfs and initialize the cassandra schema.

Currently: we have a HDFS to Spark to NoSQL (cassandraDB) connection

`setup.sh` requried for setting up directories for storing .csv files in HDFS as well as adding cassandra keyspace

