-- 20. Data warehouse model design
-- 20.1 Create schema data warehouse 
CREATE SCHEMA IF NOT EXISTS dw;

-- 20.2 Build dimensions
DROP TABLE IF EXISTS dw.dim_users CASCADE;
CREATE TABLE dw.dim_users AS
SELECT
    user_id,
    full_name,
    city,
    signup_date,
    DATE_TRUNC('month', signup_date)::DATE AS signup_cohort_month
FROM users;

DROP TABLE IF EXISTS dw.dim_restaurants CASCADE;
CREATE TABLE dw.dim_restaurants AS
SELECT
    restaurant_id,
    res_name,
    res_city,
    cuisine_type,
    commission_rate
FROM restaurants;

ALTER TABLE dw.dim_users ADD PRIMARY KEY (user_id);
ALTER TABLE dw.dim_restaurants ADD PRIMARY KEY (restaurant_id);

-- 20.3 Create fact and dims
DROP TABLE IF EXISTS dw.fact_orders CASCADE;
CREATE TABLE dw.fact_orders AS
WITH successful_payments AS (
    SELECT DISTINCT order_id, payment_method
    FROM payments
    WHERE payment_status = 'Successful'
)
SELECT
    o.order_id,
    o.user_id,
    o.restaurant_id,
    DATE(o.order_time) AS order_date,
    o.status,
    r.commission_rate,
    sp.payment_method,
    o.subtotal,
    COALESCE(o.discount_amount, 0) AS discount_amount,
    o.subtotal - COALESCE(o.discount_amount, 0) AS net_revenue,
    ROUND((o.subtotal - COALESCE(o.discount_amount, 0)) * r.commission_rate, 2) AS platform_commission,
    ROUND(EXTRACT(EPOCH FROM (o.delivery_time - o.order_time)) / 60.0, 1) AS delivery_minutes
FROM orders o
JOIN restaurants r ON o.restaurant_id = r.restaurant_id
JOIN successful_payments sp ON o.order_id = sp.order_id
WHERE o.status = 'Completed';

ALTER TABLE dw.fact_orders ADD PRIMARY KEY (order_id);
ALTER TABLE dw.fact_orders ADD FOREIGN KEY (user_id) REFERENCES dw.dim_users(user_id);
ALTER TABLE dw.fact_orders ADD FOREIGN KEY (restaurant_id) REFERENCES dw.dim_restaurants(restaurant_id);


SELECT 
    r.cuisine_type,
    u.city AS customer_city,
    COUNT(f.order_id) AS total_orders,
    SUM(f.net_revenue) AS net_sum,
    ROUND(AVG(f.delivery_minutes),1) AS avg_delivery_mins
FROM dw.fact_orders f
JOIN dw.dim_restaurants r ON f.restaurant_id = r.restaurant_id
JOIN dw.dim_users u ON f.user_id = u.user_id
GROUP BY r.cuisine_type, u.city
ORDER BY r.cuisine_type ASC, net_sum DESC;
