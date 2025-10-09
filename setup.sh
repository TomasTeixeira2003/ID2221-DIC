docker exec -it namenode hdfs dfs -mkdir /project
docker exec -it namenode hdfs dfs -mkdir /project/models
docker exec -it namenode hdfs dfs -chmod -R 777 /project
docker cp SwedenHousingPrices.csv namenode:/tmp/
docker exec -it namenode hdfs dfs -put /tmp/SwedenHousingPrices.csv /project/models/
#docker exec -it namenode hdfs dfs -rm -r /project/models/output
docker exec -i cassandra-1 cqlsh < cassandra-init/init.cql
