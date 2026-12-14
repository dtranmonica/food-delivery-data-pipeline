-- 19. Partition data based on time using (Table Partitioning) & (Partition Pruning)
-- 19.1 Create parent partitioned table
DROP TABLE IF EXISTS orders_partitioned;
DROP TABLE IF EXISTS default_2026;
DROP TABLE IF EXISTS q1_2026;
DROP TABLE IF EXISTS q2_2026;
DROP TABLE IF EXISTS q3_2026;
DROP TABLE IF EXISTS q4_2026;

CREATE TABLE IF NOT EXISTS orders_partitioned(
    order_id INTEGER NOT NULL,
    user_id INTEGER NOT NULL REFERENCES users(user_id),
    restaurant_id INTEGER NOT NULL REFERENCES restaurants(restaurant_id),
    order_time TIMESTAMP NOT NULL,
    delivery_time TIMESTAMP,
    status VARCHAR(20) NOT NULL DEFAULT 'Pending'
        CHECK (status IN ('Pending', 'Completed', 'Cancelled', 'Refunded')),
    subtotal NUMERIC(10,2) NOT NULL,
    discount_amount NUMERIC(10,2),
    PRIMARY KEY (order_id, order_time)
) PARTITION BY RANGE (order_time);

-- 19.2 Create partitioned tables every three months and default
CREATE TABLE IF NOT EXISTS default_2026 PARTITION OF orders_partitioned DEFAULT;

CREATE TABLE IF NOT EXISTS q1_2026 PARTITION OF orders_partitioned 
    FOR VALUES FROM ('2026-01-01') TO ('2026-04-01');

CREATE TABLE IF NOT EXISTS q2_2026 PARTITION OF orders_partitioned 
    FOR VALUES FROM ('2026-04-01') TO ('2026-07-01');

CREATE TABLE IF NOT EXISTS q3_2026 PARTITION OF orders_partitioned 
    FOR VALUES FROM ('2026-07-01') TO ('2026-10-01');

CREATE TABLE IF NOT EXISTS q4_2026 PARTITION OF orders_partitioned 
    FOR VALUES FROM ('2026-10-01') TO ('2027-01-01');

CREATE TABLE IF NOT EXISTS default_2026 PARTITION OF orders_partitioned DEFAULT;

-- 19.3 Fill data from orders table to orders_partitioned
INSERT INTO orders_partitioned(
    order_id, user_id, restaurant_id, status,
    order_time, delivery_time, subtotal, discount_amount
)
SELECT 
    order_id, user_id, restaurant_id, status,
    order_time, delivery_time, subtotal, discount_amount
FROM orders;

-- 19.4 Measure performance
EXPLAIN (ANALYZE, BUFFERS)
SELECT COUNT(*)
FROM orders_partitioned
WHERE order_time >= '2026-08-01' 
AND order_time < '2026-09-01';




