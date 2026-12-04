-- =====================================================
-- 04 Customer segmentation: RFM and cohort retention
-- =====================================================

-- A. RFM per customer (Recency, Frequency, Monetary)
-- Frequency is used as a repeat flag: 97% of customers order only once,
-- so splitting frequency into 5 quantiles would be meaningless.
CREATE OR REPLACE VIEW vw_customer_rfm AS
WITH customer_orders AS (
    SELECT
        c.customer_unique_id,
        MAX(c.customer_state)                 AS customer_state,
        MAX(o.order_purchase_timestamp)::date AS last_order_date,
        COUNT(DISTINCT o.order_id)            AS frequency,
        SUM(p.payment_value)                  AS monetary
    FROM orders o
    JOIN customers c      ON c.customer_id = o.customer_id
    JOIN order_payments p ON p.order_id    = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
),
scored AS (
    SELECT
        *,
        (SELECT MAX(last_order_date) FROM customer_orders) + 1 - last_order_date AS recency_days,
        NTILE(5) OVER (ORDER BY last_order_date) AS r_score,   -- 5 = most recent
        NTILE(5) OVER (ORDER BY monetary)        AS m_score    -- 5 = highest spend
    FROM customer_orders
)
SELECT
    customer_unique_id, customer_state, last_order_date, recency_days,
    frequency, ROUND(monetary, 2) AS monetary, r_score, m_score,
    CASE
        WHEN frequency > 1 AND r_score >= 4 THEN 'Champions'
        WHEN frequency > 1                  THEN 'Loyal'
        WHEN r_score >= 4 AND m_score >= 4  THEN 'High-value new'
        WHEN r_score >= 4                   THEN 'Promising'
        WHEN r_score <= 2 AND m_score >= 4  THEN 'At risk (high value)'
        WHEN r_score <= 2                   THEN 'Lost'
        ELSE 'Needs attention'
    END AS segment
FROM scored;

-- A1. Segment summary
SELECT
    segment,
    COUNT(*)                                                    AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)          AS pct_customers,
    ROUND(SUM(monetary), 2)                                     AS revenue,
    ROUND(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 1) AS pct_revenue,
    ROUND(AVG(recency_days))                                    AS avg_recency_days,
    ROUND(AVG(monetary), 2)                                     AS avg_spend
FROM vw_customer_rfm
GROUP BY segment
ORDER BY revenue DESC;

-- B. Cohort retention: share of each first-purchase cohort that buys again N months later
CREATE OR REPLACE VIEW vw_cohort_retention AS
WITH purchases AS (
    SELECT c.customer_unique_id,
           DATE_TRUNC('month', o.order_purchase_timestamp)::date AS order_month
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
),
first_purchase AS (
    SELECT customer_unique_id, MIN(order_month) AS cohort_month
    FROM purchases
    GROUP BY customer_unique_id
),
activity AS (
    SELECT DISTINCT
        f.cohort_month,
        p.customer_unique_id,
        (EXTRACT(YEAR  FROM AGE(p.order_month, f.cohort_month)) * 12
       + EXTRACT(MONTH FROM AGE(p.order_month, f.cohort_month)))::int AS month_number
    FROM purchases p
    JOIN first_purchase f USING (customer_unique_id)
),
cohort_size AS (
    SELECT cohort_month, COUNT(*) AS cohort_customers
    FROM first_purchase
    GROUP BY cohort_month
)
SELECT
    a.cohort_month,
    s.cohort_customers,
    a.month_number,
    COUNT(DISTINCT a.customer_unique_id) AS active_customers,
    ROUND(100.0 * COUNT(DISTINCT a.customer_unique_id) / s.cohort_customers, 2) AS retention_pct
FROM activity a
JOIN cohort_size s USING (cohort_month)
GROUP BY a.cohort_month, s.cohort_customers, a.month_number;

-- B1. Average retention by months since first purchase (2017+ cohorts)
SELECT
    month_number,
    ROUND(AVG(retention_pct), 2) AS avg_retention_pct
FROM vw_cohort_retention
WHERE cohort_month >= '2017-01-01'
  AND month_number BETWEEN 0 AND 6
GROUP BY month_number
ORDER BY month_number;