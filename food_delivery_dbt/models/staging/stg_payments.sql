SELECT DISTINCT
    order_id,
    payment_method,
    payment_status,
    paid_at
FROM {{ source('public', 'payments') }}
WHERE payment_status = 'Successful'
