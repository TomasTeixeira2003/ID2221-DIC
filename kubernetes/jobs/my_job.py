from pyspark.sql import SparkSession
from pyspark.sql.functions import col, avg, count
import uuid
from pyspark.sql.functions import udf, split, trim, row_number, percent_rank, floor, round
from pyspark.sql.types import StringType
from pyspark.sql import Window

# Initialize Spark session with HDFS support
spark = SparkSession.builder \
    .appName("DataScienceProject") \
    .config("spark.jars.packages", "com.datastax.spark:spark-cassandra-connector_2.12:3.5.0") \
    .config("spark.cassandra.connection.host", "cassandra") \
    .config("spark.cassandra.connection.port", "9042") \
    .config("spark.hadoop.fs.defaultFS", "hdfs://hdfs-namenode:8020") \
    .getOrCreate()

file_path = '/project/models/'
file_name = 'SwedenHousingPrices.csv'

df = spark.read.csv(file_path + file_name, 
                   header=True, 
                   inferSchema=True)

df = df.toDF(
    'ad_id', 'date_published', 'typology', 'asking_price_sek',
    'land_area_sqm', 'living_area_sqm', 'sqm_price_sek',
    'number_rooms', 'address', 'location', 'coordinates'
)

# 2. add the municpality column based on the location 
df_with_municipality = df \
    .withColumn("municipality", trim(split(df["location"], ",")[1])) \
    .withColumn("latitude", trim(split(df["coordinates"], ",")[0])) \
    .withColumn("longitude", trim(split(df["coordinates"], ",")[1])) 

# 3. group by municipality
grouped_df = df_with_municipality.groupBy("municipality")

# 4. aggregate price per sm into average price per sm as well as counting amount of properties per municipality
## Add municipality lat/long
aggregated_df = grouped_df.agg(
    avg("sqm_price_sek").alias("avg_sqm_price"),
    avg("land_area_sqm").alias("avg_land_area_sqm"),
    avg("living_area_sqm").alias("avg_living_area_sqm"),
    avg("latitude").alias("municipality_latitude"),
    avg("longitude").alias("municipality_longitude"),
    count("*").alias("property_count")
)

# 5. add column for affordability rank
affordability_df = aggregated_df.withColumn(
    "affordability_rank",
    row_number().over(Window.orderBy("avg_sqm_price"))
)

# 6. add total ranking based on affordability rank and property count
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