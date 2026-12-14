-- 7. Calculate revenue by payment method --
WITH successful_payments AS (
    SELECT DISTINCT order_id, payment_method
    FROM payments
    WHERE payment_status = 'Successful'
)
SELECT 
    sp.payment_method,
    COUNT(o.order_id) AS total_orders,
    SUM(o.subtotal - COALESCE(o.discount_amount, 0)) AS net_revenue,
    ROUND(AVG(o.subtotal - COALESCE(discount_amount, 0)), 2) AS avg_order_value
FROM orders o
JOIN successful_payments sp ON o.order_id = sp.order_id
WHERE o.status = 'Completed'
GROUP BY sp.payment_method
ORDER BY net_revenue DESC;

-- 8. Find the VIP customer, whose spending is higher than the average spending --
WITH user_spending AS (
    SELECT o.user_id,
           SUM(o.subtotal - COALESCE(o.discount_amount,0)) AS total_spent
    FROM orders o
    WHERE o.status = 'Completed'
    GROUP BY o.user_id
)
SELECT 
       u.user_id,
       u.full_name,
       u.city,
       us.total_spent
FROM users u
JOIN user_spending us ON us.user_id = u.user_id
WHERE us.total_spent > (
    SELECT AVG(total_spent)
    FROM user_spending
)
ORDER BY us.total_spent DESC
LIMIT 15;

-- 9. Calculating revenue share of each city --
WITH city_sales AS (
    SELECT 
           r.res_city,
           SUM(o.subtotal - COALESCE(o.discount_amount,0)) AS city_revenue
    FROM restaurants r
    JOIN orders o ON o.restaurant_id = r.restaurant_id
    WHERE o.status = 'Completed'
    GROUP BY r.res_city
),
total_sales AS (
    SELECT SUM(city_revenue) AS grand_total
    FROM city_sales
)
SELECT 
        cs.res_city,
        cs.city_revenue,
        ROUND((cs.city_revenue * 100.0/ ts.grand_total), 2) AS revenue_share_pct
FROM city_sales cs
CROSS JOIN total_sales ts
ORDER BY cs.city_revenue DESC;
