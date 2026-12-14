-- 10. Finding top 2 highest revenue by restaurant and by city --
WITH ranked_restaurants AS (
    SELECT
        r.res_name,
        r.res_city,
        SUM(o.subtotal - COALESCE(o.discount_amount,0)) AS res_revenue,
        DENSE_RANK() OVER(
            PARTITION BY r.res_city
            ORDER BY SUM(o.subtotal - COALESCE(o.discount_amount,0)) DESC
        ) AS city_rank
    FROM restaurants r
    JOIN orders o ON o.restaurant_id = r.restaurant_id
    WHERE o.status = 'Completed'
    GROUP BY r.res_city, r.restaurant_id, r.res_name
)

SELECT 
    res_city,
    res_name,
    res_revenue,
    city_rank
FROM ranked_restaurants
WHERE city_rank <= 2
ORDER BY res_city, city_rank;

-- 11. Analyse increased revenue monthly --
WITH monthly_sales AS(
    SELECT 
        DATE_TRUNC('month', order_time)::DATE AS order_month,
        SUM(subtotal - COALESCE(discount_amount,0)) AS monthly_revenue
    FROM orders
    WHERE status = 'Completed'
    GROUP BY order_month
)
SELECT
    order_month,
    monthly_revenue,
    LAG(monthly_revenue) OVER (ORDER BY order_month) AS prev_month_revenue,
    ROUND(
        (monthly_revenue - LAG(monthly_revenue) OVER (ORDER BY order_month)) * 100.0
        / LAG(monthly_revenue) OVER (ORDER BY order_month),
        2
    ) AS mom_growth_pct
FROM monthly_sales
ORDER BY order_month;

--12. Calculate the incremental revenue by the time of each user --
SELECT 
    user_id,
    order_id,
    order_time,
    subtotal - COALESCE(discount_amount,0) AS order_amount,
    SUM(subtotal - COALESCE(discount_amount,0)) OVER (
        PARTITION BY user_id
        ORDER BY order_time ASC, order_id ASC
    ) AS cumulative_spent
FROM orders
WHERE status = 'Completed'
AND user_id BETWEEN 1 AND 5
ORDER BY user_id ASC, order_time ASC, order_id ASC;

-- 13. Calculate the days gap between users' orders --

WITH prev_order AS(
    SELECT 
        user_id,
        order_id,
        order_time,
        LAG(order_time) OVER (
            PARTITION by user_id 
            ORDER BY order_time ASC, order_id ASC
        ) AS prev_order_time
FROM orders
WHERE status = 'Completed'
AND user_id BETWEEN 1 AND 10
)

SELECT 
        user_id,
        order_id,
        order_time,
        prev_order_time,
        ROUND(EXTRACT(EPOCH FROM (order_time - prev_order_time)) / 86400.0,1) AS days_since_last_order
FROM prev_order
ORDER BY user_id ASC, order_time ASC, order_id ASC;

-- 14. Compare individual spending with the average revenue of each restaurant --
WITH avg_sale_per_resto AS (
    SELECT 
        r.res_name,
        o.order_id,
        o.subtotal - COALESCE(o.discount_amount,0) AS order_amount,
        ROUND(
            AVG(o.subtotal - COALESCE(o.discount_amount,0)) OVER (
                PARTITION BY r.restaurant_id
            ), 2
        ) AS res_avg_order_value
    FROM restaurants r
    JOIN orders o ON o.restaurant_id = r.restaurant_id
    WHERE o.status = 'Completed'
)

SELECT
    order_id,
    res_name,
    order_amount,
    res_avg_order_value,
    order_amount - res_avg_order_value AS diff_from_res_avg
FROM avg_sale_per_resto
WHERE order_id <= 20
ORDER BY diff_from_res_avg;

-- 15. Divide customers into four tier by their spending --
WITH valid_spending AS(
    SELECT
        user_id,
        SUM(subtotal - COALESCE(discount_amount,0)) AS total_spent
    FROM orders
    WHERE status = 'Completed'
    GROUP BY user_id
),

quartile AS(
    SELECT 
        vs.user_id,
        u.full_name,
        vs.total_spent,
        NTILE(4) OVER (
            ORDER BY total_spent DESC
        ) AS spending_quartile
    FROM valid_spending vs
    JOIN users u ON u.user_id = vs.user_id
)

SELECT
    user_id,
    full_name,
    total_spent,
    spending_quartile,
    CASE
        WHEN spending_quartile = 1 THEN 'Tier 1 - Platinum'
        WHEN spending_quartile = 2 THEN 'Tier 2 - Gold'
        WHEN spending_quartile = 3 THEN 'Tier 3 - Silver'
        WHEN spending_quartile = 4 THEN 'Tier 4 - Bronze'
    END AS customer_tier
FROM quartile
ORDER BY spending_quartile ASC, total_spent DESC