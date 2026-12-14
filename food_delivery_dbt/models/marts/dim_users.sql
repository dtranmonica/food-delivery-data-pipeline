SELECT
    user_id,
    full_name,
    city,
    signup_date,
    signup_cohort_month
FROM {{ ref('stg_users') }}
