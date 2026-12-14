SELECT
    user_id,
    TRIM(full_name) AS full_name,
    TRIM(city) AS city,
    street_address,
    signup_date,
    DATE_TRUNC('month', signup_date)::DATE AS signup_cohort_month,
    referral_code,
    updated_at
FROM {{ source('public', 'users')}}
