from pyspark.sql import SparkSession
from pyspark.sql.functions import col, avg, count, desc
import uuid
from pyspark.sql.functions import udf
from pyspark.sql.types import StringType

# Initialize Spark session with HDFS support
spark = SparkSession.builder \
    .appName("DataScienceProject") \
    .config("spark.jars.packages", "com.datastax.spark:spark-cassandra-connector_2.12:3.5.0") \
    .config("spark.cassandra.connection.host", "cassandra") \
    .config("spark.cassandra.connection.port", "9042") \
    .config("spark.hadoop.fs.defaultFS", "hdfs://hdfs-namenode:8020") \
    .getOrCreate()

file_path = '/project/models/'
file_name = 'test.csv'

df = spark.read.csv(file_path + file_name, 
                   header=False, 
                   inferSchema=False)

def uppercase_strings_only(row):
    """Uppercase only string fields, leave others unchanged"""
    return tuple(
        field.upper() if isinstance(field, str) else field
        for field in row
    )

rdd = df.rdd.map(uppercase_strings_only)
df2 = rdd.toDF(['name', 'surname', 'country'])


# UDF to generate UUIDs
uuid_udf = udf(lambda: str(uuid.uuid4()), StringType())
df_with_id = df2.withColumn("id", uuid_udf())

(df_with_id.write
   .format("org.apache.spark.sql.cassandra")
   .option("keyspace", "dataintensivecomputing")
   .option("table", "partners")
   .mode("append")
   .save())