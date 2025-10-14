CREATE KEYSPACE IF NOT EXISTS dataintensivecomputing 
WITH replication = {
    'class': 'SimpleStrategy', 
    'replication_factor': 1
};

USE dataintensivecomputing;

-- Table for processed data
CREATE TABLE property_scores (
    municipality TEXT PRIMARY KEY,
    affordability_rank INT,
    avg_sqm_price DOUBLE,
    property_count INT,
    price_norm DOUBLE,
    count_norm DOUBLE,
    combined_score DOUBLE,
    overall_rank INT,
    municipality_lattitude DOUBLE,
    municipality_longitude DOUBLE,
    municipality_lat_bin TEXT,
    municipality_long_bin TEXT
);