-- Revenue metrics for a mobile game (PostgreSQL, schema "project")
-- Grain: 1 row = user x payment month
-- Output: the table used as the data source for the Tableau dashboard
WITH monthly_revenue AS (
    -- CTE-1: revenue of each user per calendar month
    SELECT
        DATE(DATE_TRUNC('month', gp.payment_date)) AS payment_month,
        gp.user_id,
        SUM(gp.revenue_amount_usd)                 AS total_revenue
    FROM project.games_payments gp
    GROUP BY 1, 2
),
settlement_months AS (
    -- CTE-2: helper months and previous revenue
    SELECT
        mr.*,
        DATE(mr.payment_month - INTERVAL '1 month') AS previous_calendar_month,
        DATE(mr.payment_month + INTERVAL '1 month') AS next_calendar_month,
        LAG(mr.payment_month) OVER (PARTITION BY mr.user_id ORDER BY mr.payment_month) AS previous_paid_month,
        LEAD(mr.payment_month) OVER (PARTITION BY mr.user_id ORDER BY mr.payment_month) AS next_paid_month,
        LAG(mr.total_revenue) OVER (PARTITION BY mr.user_id ORDER BY mr.payment_month) AS previous_paid_month_revenue
    FROM monthly_revenue mr
),
metrics AS (
    -- CTE-3: metric calculation
    SELECT
        sm.*,
        -- New: the user's first payment
        CASE WHEN sm.previous_paid_month IS NULL
             THEN sm.total_revenue END AS new_mrr,
        CASE WHEN sm.previous_paid_month IS NULL
             THEN 1 END AS new_paid_users,
        -- Churn: no payment in the next calendar month
        -- (the last month in the data has no next month, so all its payers are flagged;
        --  the dashboard shows churn in the month after the last payment and stops at December)
        CASE WHEN sm.next_paid_month IS NULL
                  OR sm.next_paid_month != sm.next_calendar_month
             THEN sm.total_revenue END AS churned_revenue,
        CASE WHEN sm.next_paid_month IS NULL
                  OR sm.next_paid_month != sm.next_calendar_month
             THEN 1 END AS churned_users,
        CASE WHEN sm.next_paid_month IS NULL
                  OR sm.next_paid_month != sm.next_calendar_month
             THEN sm.next_calendar_month END AS churn_month,
        -- Expansion / Contraction: the user also paid in the previous calendar month
        CASE WHEN sm.previous_paid_month = sm.previous_calendar_month
                  AND sm.total_revenue > sm.previous_paid_month_revenue
             THEN sm.total_revenue - sm.previous_paid_month_revenue END AS expansion_revenue,
        CASE WHEN sm.previous_paid_month = sm.previous_calendar_month
                  AND sm.total_revenue < sm.previous_paid_month_revenue
             THEN sm.total_revenue - sm.previous_paid_month_revenue END AS contraction_revenue,
        -- Back from churn: the user returned after skipped months
        CASE WHEN sm.previous_paid_month IS NOT NULL
                  AND sm.previous_paid_month != sm.previous_calendar_month
             THEN sm.total_revenue END AS back_from_churn_revenue,
        CASE WHEN sm.previous_paid_month IS NOT NULL
                  AND sm.previous_paid_month != sm.previous_calendar_month
             THEN 1 END AS back_from_churn_users
    FROM settlement_months sm
)
-- Main query: add user attributes for the dashboard filters
SELECT
    m.*,
    gpu.game_name,
    gpu.language,
    gpu.age,
    gpu.has_older_device_model
FROM metrics m
LEFT JOIN project.games_paid_users gpu
       ON m.user_id = gpu.user_id
ORDER BY m.payment_month, m.user_id;
