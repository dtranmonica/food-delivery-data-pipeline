-- 22. User Cohort Retention Analysis
WITH user_cohorts AS (
    SELECT 
           user_id,
           signup_cohort_month
    FROM dw.dim_users
),

cohort_sizes AS(
    SELECT 
        signup_cohort_month,
        COUNT(DISTINCT user_id) AS cohort_size
    FROM user_cohorts
    GROUP BY signup_cohort_month
),

order_activities AS (
    SELECT DISTINCT
            user_id,
            DATE_TRUNC('month', order_date)::DATE AS activity_month
    FROM dw.fact_orders
),

cohort_index AS (
    SELECT 
           uc.user_id,
           uc.signup_cohort_month,
           oa.activity_month,
           (EXTRACT(YEAR FROM oa.activity_month) - EXTRACT(YEAR FROM uc.signup_cohort_month)) * 12 + 
           (EXTRACT(MONTH FROM oa.activity_month) - EXTRACT(MONTH FROM uc.signup_cohort_month)) AS month_number
    FROM user_cohorts uc
    JOIN order_activities oa ON uc.user_id = oa.user_id
    WHERE oa.activity_month >= uc.signup_cohort_month
),

cohort_counts AS (
    SELECT
        signup_cohort_month,
        month_number,
        COUNT(DISTINCT user_id) AS active_users
    FROM cohort_index
    GROUP BY signup_cohort_month, month_number
)

SELECT
    cc.signup_cohort_month,
    cc.month_number,
    cc.active_users,
    ROUND(
        cc.active_users * 100.0 / cs.cohort_size,
        1
    ) AS retention_rate_pct
FROM cohort_counts cc
JOIN cohort_sizes cs ON cc.signup_cohort_month = cs.signup_cohort_month
ORDER BY cc.signup_cohort_month ASC, cc.month_number ASC;


-- 23. Customer Behavioural Segmentation via RFM analysis
WITH rfm_analysis AS (
    SELECT 
        user_id,
        MAX(order_date) AS last_order_date,
        (SELECT MAX(order_date) FROM dw.fact_orders) - MAX(order_date) AS recency_days,
        COUNT(order_id) AS frequency_orders,
        SUM(net_revenue) AS monetary_value
    FROM dw.fact_orders
    GROUP BY user_id
),

ranking AS(
    SELECT 
        user_id,
        recency_days,
        frequency_orders,
        monetary_value,
        NTILE(4) OVER (ORDER BY recency_days DESC) AS r_score,
        NTILE(4) OVER (ORDER BY frequency_orders ASC) AS f_score,
        NTILE(4) OVER (ORDER BY monetary_value ASC) AS m_score
    FROM rfm_analysis
)

SELECT 
    r.user_id,
    u.full_name,
    r.recency_days,
    r.frequency_orders,
    r.monetary_value,
    r.r_score,
    r.f_score,
    r.m_score,
    CASE 
        WHEN r_score >= 3 AND f_score >= 3 AND m_score >= 3 THEN 'Champions'
        WHEN r_score <= 3 AND f_score >= 3 THEN 'At Risk (Loyal)'
        WHEN r_score >= 3 AND f_score <= 3 THEN 'New/Promising'
        ELSE 'Hibernating/Regular'
    END AS customer_segment
FROM ranking r
JOIN dw.dim_users u ON r.user_id = u.user_id
ORDER BY r.f_score DESC, r.r_score DESC, r.monetary_value DESC;


--24. Payment Funnel Conversion & Delivery SLA Performance 
--24A Payment Funnel by Payment Method
SELECT 
    payment_method,
    COUNT(*) AS total_attemps,
    SUM(CASE WHEN payment_status = 'Successful' THEN 1 ELSE 0 END) AS successful_payments,
    SUM(CASE WHEN payment_status = 'Failed' THEN 1 ELSE 0 END) AS failed_payments,
    ROUND(
        SUM(CASE WHEN payment_status = 'Successful' THEN 1 ELSE 0 END) * 100.0 / COUNT(*),
        1
     ) AS success_rate_pct
FROM payments
GROUP BY payment_method
ORDER BY success_rate_pct DESC, total_attemps DESC;

--24B Restaurant Delivery SLA Compliance
SELECT 
    r.restaurant_id,
    r.res_name,
    COUNT(f.order_id) AS total_orders,
    ROUND(AVG(f.delivery_minutes),1) AS avg_delivery_mins,
    SUM(CASE WHEN f.delivery_minutes > 45 THEN 1 ELSE 0 END) AS late_orders,
    ROUND(
        SUM(CASE WHEN f.delivery_minutes > 45 THEN 1 ELSE 0 END) * 100.0/ COUNT(order_id),
        1
    ) AS sla_compliance_pct 
FROM dw.fact_orders f
JOIN dw.dim_restaurants r ON f.restaurant_id = r.restaurant_id
GROUP BY r.restaurant_id, r.res_name
HAVING COUNT(f.order_id) >= 10
ORDER BY sla_compliance_pct ASC, avg_delivery_mins DESC;



WITH first_month_buyer AS(
    SELECT 
        DATE_TRUNC('month', u.signup_date)::DATE AS signup_month,
        COUNT(DISTINCT u.user_id) AS total_signups,
        COUNT(DISTINCT CASE
            WHEN DATE_TRUNC('month', o.order_date) = DATE_TRUNC('month', u.signup_date)
            THEN o.user_id
        END) AS active_in_signup_month
    FROM dw.dim_users u
    LEFT JOIN dw.fact_orders o
        ON u.user_id = o.user_id
    GROUP BY 1
    ORDER BY 1 ASC
)

SELECT SUM(active_in_signup_month)
FROM first_month_buyer;
