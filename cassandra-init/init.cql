CREATE KEYSPACE IF NOT EXISTS dataintensivecomputing 
WITH replication = {
    'class': 'SimpleStrategy', 
    'replication_factor': 1
};

USE dataintensivecomputing;

-- Table for processed data
CREATE TABLE IF NOT EXISTS partners (
    id UUID PRIMARY KEY,
    name TEXT,
    surname TEXT,
    country TEXT
);