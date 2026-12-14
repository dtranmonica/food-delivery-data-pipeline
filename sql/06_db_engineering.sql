-- 16. Measure performance and maximize query efficiency
-- When orders and payments grow up to millions records, queries using time filter (order_time), or status (status)
-- or through foreign keys (user_id, restaurant_id, order_id) will be slower if PostgreSQL scan the entire table (Seq Scan)
-- 16.1 Measure performance before indexing: check Query Plan and Execution Time
SET enable_indexscan = on;
SET enable_bitmapscan = on;

-- 16.2 Indexing 
CREATE INDEX IF NOT EXISTS idx_orders_status_order_time 
ON orders (status, order_time); -- Composite Index --

CREATE INDEX IF NOT EXISTS idx_orders_user_id
ON orders (user_id);

CREATE INDEX IF NOT EXISTS idx_orders_restaurant_id 
ON orders (restaurant_id);

CREATE INDEX IF NOT EXISTS idx_payments_order_id
ON payments (order_id); --Foreign Key Index, automatically create INDEX for PRIMARY KEY

-- 16.3 Test after indexing
EXPLAIN (ANALYZE, BUFFERS) SELECT 
    order_id,
    user_id,
    order_time,
    subtotal
FROM orders
WHERE status = 'Completed'
AND order_time BETWEEN '2026-08-01' AND '2026-09-01';

-- 17. Encapsulating revenue (unsuccesful transaction excluded) using VIEW
CREATE OR REPLACE VIEW vw_clean_completed_orders AS
WITH successful_payments AS(
    SELECT DISTINCT
        order_id,
        payment_method
    FROM payments
    WHERE payment_status = 'Successful'
)
SELECT 
    o.order_id,
    o.order_time,
    o.delivery_time,
    u.user_id,
    u.full_name AS customer_name,
    u.city AS customer_city,
    r.restaurant_id,
    r.res_name,
    r.res_city,
    r.cuisine_type,
    sp.payment_method,
    o.subtotal,
    COALESCE(o.discount_amount,0) AS discount_amount,
    o.subtotal - COALESCE(o.discount_amount,0) AS net_revenue,
    ROUND((o.subtotal - COALESCE(o.discount_amount,0)) * r.commission_rate, 2) AS platform_commission
FROM orders o
JOIN users u ON u.user_id = o.user_id
JOIN restaurants r ON r.restaurant_id = o.restaurant_id
JOIN successful_payments sp ON sp.order_id = o.order_id
WHERE o.status = 'Completed'
ORDER BY o.order_id ASC;

SELECT * FROM vw_clean_completed_orders LIMIT 10;

-- 18. Summary reports using MATERIALIZED VIEW
DROP MATERIALIZED VIEW IF EXISTS mv_daily_city_performance;

CREATE MATERIALIZED VIEW mv_daily_city_performance AS
SELECT 
    DATE(order_time) AS order_date,
    res_city,
    COUNT(DISTINCT user_id) AS unique_customers,
    COUNT(order_id) AS total_orders,
    SUM(subtotal) AS gross_total,
    SUM(net_revenue) AS total_net_revenue,
    SUM(platform_commission) AS total_commission
FROM vw_clean_completed_orders
GROUP BY DATE(order_time), res_city
ORDER BY order_date DESC, res_city;

EXPLAIN ANALYZE
SELECT *
FROM mv_daily_city_performance
ORDER BY order_date DESC;

REFRESH MATERIALIZED VIEW mv_daily_city_performance;


SELECT *
FROM mv_daily_city_performance
ORDER BY order_date DESC;





