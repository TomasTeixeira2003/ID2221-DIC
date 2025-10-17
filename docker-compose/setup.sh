docker exec -it namenode hdfs dfs -mkdir /project
docker exec -it namenode hdfs dfs -mkdir /project/models
docker exec -it namenode hdfs dfs -chmod -R 777 /project
docker cp ../common/SwedenHousingPrices.csv namenode:/tmp/
docker exec -it namenode hdfs dfs -put /tmp/SwedenHousingPrices.csv /project/models/
#docker exec -it namenode hdfs dfs -rm -r /project/models/output

CASSANDRA_CONTAINER="cassandra-1"

echo "Waiting for Cassandra container ($CASSANDRA_CONTAINER) to be ready..."

until docker exec -i $CASSANDRA_CONTAINER cqlsh -e "describe keyspaces" >/dev/null 2>&1; do
    echo "Cassandra not ready. Sleeping 5s..."
    sleep 5
done

docker exec -i $CASSANDRA_CONTAINER cqlsh < ../common/cassandra-init/init.cql

echo "Created Cassandra schema!"