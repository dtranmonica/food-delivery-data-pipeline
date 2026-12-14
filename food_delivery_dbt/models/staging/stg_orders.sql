SELECT
    order_id,
    user_id,
    restaurant_id,
    order_time,
    DATE(order_time) AS order_date,
    CASE
        WHEN delivery_time IS NOT NULL AND delivery_time < order_time THEN NULL
        ELSE delivery_time
    END AS delivery_time,
    status,
    subtotal,
    COALESCE(discount_amount, 0) AS discount_amount,
    updated_at
FROM {{ source('public', 'orders') }}
