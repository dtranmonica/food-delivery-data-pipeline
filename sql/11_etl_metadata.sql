-- 1. Add updated_at audit columns to OLTP tables
ALTER TABLE users ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE restaurants ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

-- 2. Create a trigger function to auto-update updated_at on row modification
CREATE OR REPLACE FUNCTION update_modified_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- 3. Attach triggers to OLTP tables
DROP TRIGGER IF EXISTS trg_users_updated_at ON users;
CREATE TRIGGER trg_users_updated_at
BEFORE UPDATE ON users
FOR EACH ROW EXECUTE FUNCTION update_modified_column();

DROP TRIGGER IF EXISTS trg_restaurants_updated_at ON restaurants;
CREATE TRIGGER trg_restaurants_updated_at
BEFORE UPDATE ON restaurants
FOR EACH ROW EXECUTE FUNCTION update_modified_column();

DROP TRIGGER IF EXISTS trg_orders_updated_at ON orders;
CREATE TRIGGER trg_orders_updated_at
BEFORE UPDATE ON orders
FOR EACH ROW EXECUTE FUNCTION update_modified_column();

-- 4. Create DW schema and watermark metadata table
-- Ensure the dw schema exists
CREATE SCHEMA IF NOT EXISTS dw;

-- Create metadata table to track incremental ETL watermarks
CREATE TABLE IF NOT EXISTS dw.etl_metadata (
    pipeline_name VARCHAR(100) PRIMARY KEY,
    last_loaded_id INT DEFAULT 0,
    last_loaded_timestamp TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Initialise watermark records for our target dw tables
INSERT INTO dw.etl_metadata (pipeline_name, last_loaded_id, last_loaded_timestamp)
VALUES
    ('dim_users', 0, '1970-01-01 00:00:00'),
    ('dim_restaurants', 0, '1970-01-01 00:00:00'),
    ('fact_orders', 0, '1970-01-01 00:00:00')
ON CONFLICT (pipeline_name) DO NOTHING;
