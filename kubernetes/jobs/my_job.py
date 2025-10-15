from pyspark.sql import SparkSession
from pyspark.sql.functions import col, avg, count, desc

# Initialize Spark session with HDFS support
spark = SparkSession.builder \
    .appName("DataScienceProject") \
    .config("spark.jars.packages", "com.datastax.spark:spark-cassandra-connector_2.12:3.5.0") \
    .config("spark.cassandra.connection.host", "cassandra") \
    .config("spark.cassandra.connection.port", "9042") \
    .config("spark.hadoop.fs.defaultFS", "hdfs://hdfs-namenode:8020") \
    .getOrCreate()

print("Spark session created successfully!")
print(f"Spark version: {spark.version}")
file_path = '/project/models/'
file_name = 'SwedenHousingPrices.csv'

df = spark.read.csv(file_path + file_name, 
                   header=True, 
                   inferSchema=True)

df.show(5)

print(f"\nTotal records: {df.count()}")

def uppercase_strings_only(row):
    """Uppercase only string fields, leave others unchanged"""
    return tuple(
        field.upper() if isinstance(field, str) else field
        for field in row
    )

rdd = df.rdd.map(uppercase_strings_only)
df2 = rdd.toDF(['ad_id', 'date_published', 'typology', 'asking_price_sek', 'land_area_sqm', 'living_area_sqm', 'sqm_price_sek', 'number_rooms', 'address', 'location', 'coordenates'])
import uuid
from pyspark.sql.functions import udf, split, trim, row_number, percent_rank, floor, round
from pyspark.sql.types import StringType
from pyspark.sql import Window

# UDF to generate UUIDs
uuid_udf = udf(lambda: str(uuid.uuid4()), StringType())

# 1. add the "ad_id" column
df_with_id = df2.withColumn("ad_id", uuid_udf())

# 2. add the municpality column based on the location 
df_with_municipality = df_with_id \
    .withColumn("municipality", trim(split(df_with_id["location"], ",")[1])) \
    .withColumn("latitude", trim(split(df_with_id["coordenates"], ",")[0])) \
    .withColumn("longitude", trim(split(df_with_id["coordenates"], ",")[1])) 

# 3. group by municipality
grouped_df = df_with_municipality.groupBy("municipality")

# 4. aggregate price per sm into average price per sm as well as counting amount of properties per municipality
## Add municipality lat/long
aggregated_df = grouped_df.agg(
    avg("sqm_price_sek").alias("avg_sqm_price"),
    avg("latitude").alias("municipality_latitude"),
    avg("longitude").alias("municipality_longitude"),
    count("*").alias("property_count")
)

# 4.5 add grid binning for lat/long (e.g., 0.01 degree bins ~ 1.1 km)
BIN_SIZE = 0.01

binned_df = aggregated_df \
    .withColumn("lat_bin", round(floor(col("municipality_latitude") / BIN_SIZE) * BIN_SIZE, 2)) \
    .withColumn("long_bin", round(floor(col("municipality_longitude") / BIN_SIZE) * BIN_SIZE, 2))

# 5. add column for affordability rank
affordability_df = binned_df.withColumn(
    "affordability_rank",
    row_number().over(Window.orderBy("avg_sqm_price"))
)

# 6. add total rankning based on affordability rank and property count
window_price = Window.orderBy("avg_sqm_price")
window_count = Window.orderBy(col("property_count").desc())

## Lower is best for the combined score which is weighted in favor of price comapred to property count (60/40)
result_df = affordability_df \
    .withColumn("price_norm", percent_rank().over(window_price)) \
    .withColumn("count_norm", percent_rank().over(window_count)) \
    .withColumn("combined_score", col("price_norm") * 0.6 + col("count_norm") * 0.4) \
    .withColumn("overall_rank", row_number().over(Window.orderBy("combined_score")))

(result_df.write
   .format("org.apache.spark.sql.cassandra")
   .option("keyspace", "dataintensivecomputing")
   .option("table", "property_scores")
   .mode("append")
   .save())