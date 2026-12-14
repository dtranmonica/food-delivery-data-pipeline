SELECT
    restaurant_id,
    TRIM(res_name) AS res_name,
    TRIM(res_city) AS res_city,
    res_address,
    TRIM(cuisine_type) AS cuisine_type,
    commission_rate,
    updated_at
FROM {{ source('public', 'restaurants') }}