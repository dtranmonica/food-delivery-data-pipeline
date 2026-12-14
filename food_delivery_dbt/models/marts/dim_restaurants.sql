SELECT
    restaurant_id,
    res_name,
    res_city,
    cuisine_type, 
    commission_rate
FROM {{ ref('stg_restaurants') }}
