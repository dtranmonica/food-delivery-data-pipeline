WITH orders AS (
    SELECT * FROM {{ ref('stg_orders') }}
    WHERE status = 'Completed'
),
restaurants AS (
    SELECT * FROM {{ ref('stg_restaurants') }}
),
payments AS (
    SELECT * FROM {{ ref('stg_payments') }}
)

SELECT 
    o.order_id,
    o.user_id,
    o.restaurant_id,
    o.order_date,
    o.status,
    r.commission_rate,
    p.payment_method,
    o.subtotal,
    o.discount_amount,
    (o.subtotal - o.discount_amount) AS net_revenue,
    ROUND((o.subtotal - o.discount_amount) * r.commission_rate, 2) AS platform_commission,
    ROUND(EXTRACT(EPOCH FROM (o.delivery_time - o.order_time)) / 60.0, 1) AS delivery_minutes
FROM orders o
JOIN restaurants r ON o.restaurant_id = r.restaurant_id
JOIN payments p ON o.order_id = p.order_id