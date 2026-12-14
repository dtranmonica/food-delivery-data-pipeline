-- 1. DATA QUALITY CHECK --
SELECT
    order_id,
    user_id,
    order_time,
    delivery_time,
    CASE 
        WHEN delivery_time IS NULL THEN 'Missing delivery_time'
        WHEN delivery_time > order_time THEN 'Invalid timestamp'
    END AS error_type
FROM orders
WHERE status = 'Completed'
AND (delivery_time IS NULL OR delivery_time > order_time);

-- 2. CLASSIFIY ORDER TIME BY DISH --
SELECT 
    CASE
        WHEN EXTRACT(HOUR FROM order_time) BETWEEN 6 AND 10 THEN 'Morning'
        WHEN EXTRACT(HOUR FROM order_time) BETWEEN 11 AND 13 THEN 'Lunch'
        WHEN EXTRACT(HOUR FROM order_time) BETWEEN 14 AND 17 THEN 'Afternoon'
        ELSE 'Evening/Night'
    END AS time_slot,
    COUNT(*) AS total_orders
FROM orders
GROUP BY time_slot
ORDER BY total_orders DESC;

--3. Compute actual amount affter applying discount--
SELECT order_id,
       status,
       subtotal,
       discount_amount,
       subtotal - COALESCE(discount_amount, 0) AS net_amount
FROM orders
ORDER BY order_id
LIMIT 15;

SELECT
    restaurant_id,
    res_name,
    cuisine_type
FROM restaurants
WHERE cuisine_type = 'Vietnamese'
LIMIT 10;