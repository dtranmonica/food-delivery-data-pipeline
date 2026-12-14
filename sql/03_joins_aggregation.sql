-- 4. Restaurant Performance Evaluation --
SELECT r.restaurant_id, 
       r.res_name,
    SUM(CASE WHEN o.status = 'Completed' THEN 1 ELSE 0 END) AS completed_orders,
    SUM(CASE WHEN o.status = 'Cancelled' THEN 1 ELSE 0 END) AS cancelled_orders,
    SUM(CASE WHEN o.status = 'Completed' THEN (o.subtotal - COALESCE(o.discount_amount, 0)) ELSE 0 END) AS total_revenue,
    ROUND(
        SUM(CASE WHEN o.status = 'Completed' THEN (o.subtotal - COALESCE(o.discount_amount, 0)) ELSE 0 END) * r.commission_rate,2)
        AS platform_commission
FROM restaurants r 
JOIN orders o ON r.restaurant_id = o.restaurant_id
GROUP BY r.restaurant_id, r.res_name, r.commission_rate
HAVING SUM(CASE WHEN o.status = 'Completed' THEN 1 ELSE 0 END) >= 25
ORDER BY platform_commission DESC;

-- 5. Find inactive/churn users --
SELECT 
    u.user_id,
    u.full_name,
    u.city,
    u.signup_date,
    MAX(o.order_time) AS last_order_date
FROM users AS u
LEFT JOIN orders AS o ON u.user_id = o.user_id
GROUP BY u.user_id, u.full_name, u.city, u.signup_date
HAVING MAX(o.order_time) IS NULL 
    OR MAX(o.order_time) < TIMESTAMP '2026-11-30' - INTERVAL '60 days'
ORDER BY last_order_date NULLS FIRST, u.user_id;

-- 6. Best Seller by Cuisine --
SELECT i.dish_name,
       r.cuisine_type,
       SUM(i.quantity) AS total_quantity_sold,
       SUM(i.quantity * i.unit_price) AS dish_revenue
FROM order_items AS i
JOIN orders AS o ON o.order_id = i.order_id
JOIN restaurants AS r ON r.restaurant_id = o.restaurant_id
WHERE o.status = 'Completed'
  AND r.cuisine_type IN ('Vietnamese', 'Japanese')
GROUP BY i.dish_name, r.cuisine_type
ORDER BY dish_revenue DESC
LIMIT 5;




