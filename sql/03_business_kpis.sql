-- =====================================================
-- 03 Business KPIs (delivered orders only)
-- =====================================================

-- 1. Overall KPIs: orders, customers, revenue, average order value
SELECT
    COUNT(DISTINCT o.order_id)                                  AS orders,
    COUNT(DISTINCT c.customer_unique_id)                        AS customers,
    ROUND(SUM(p.payment_value), 2)                              AS revenue,
    ROUND(SUM(p.payment_value) / COUNT(DISTINCT o.order_id), 2) AS avg_order_value
FROM orders o
JOIN customers c      ON c.customer_id = o.customer_id
JOIN order_payments p ON p.order_id    = o.order_id
WHERE o.order_status = 'delivered';

-- 2. Monthly revenue with month-over-month growth (CTE + window function)
WITH monthly AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp)::date AS month,
        COUNT(DISTINCT o.order_id)                            AS orders,
        SUM(p.payment_value)                                  AS revenue
    FROM orders o
    JOIN order_payments p ON p.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
)
SELECT
    month,
    orders,
    ROUND(revenue, 2) AS revenue,
    ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY month))
                / LAG(revenue) OVER (ORDER BY month), 1) AS mom_growth_pct
FROM monthly
ORDER BY month;

-- 3. Top 10 product categories by revenue
SELECT
    COALESCE(t.product_category_name_english, pr.product_category_name, 'unknown') AS category,
    COUNT(DISTINCT i.order_id) AS orders,
    ROUND(SUM(i.price), 2)     AS product_revenue,
    ROUND(AVG(i.price), 2)     AS avg_item_price
FROM order_items i
JOIN orders o        ON o.order_id    = i.order_id
JOIN products pr     ON pr.product_id = i.product_id
LEFT JOIN category_translation t ON t.product_category_name = pr.product_category_name
WHERE o.order_status = 'delivered'
GROUP BY 1
ORDER BY product_revenue DESC
LIMIT 10;

-- 4. Revenue by customer state
SELECT
    c.customer_state,
    COUNT(DISTINCT o.order_id)     AS orders,
    ROUND(SUM(p.payment_value), 2) AS revenue,
    ROUND(SUM(p.payment_value) / COUNT(DISTINCT o.order_id), 2) AS avg_order_value
FROM orders o
JOIN customers c      ON c.customer_id = o.customer_id
JOIN order_payments p ON p.order_id    = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_state
ORDER BY revenue DESC;

-- 5. Repeat purchase rate (customer_unique_id = the real person)
WITH customer_orders AS (
    SELECT c.customer_unique_id, COUNT(DISTINCT o.order_id) AS n_orders
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT
    COUNT(*)                                     AS customers,
    SUM(CASE WHEN n_orders > 1 THEN 1 ELSE 0 END) AS repeat_customers,
    ROUND(100.0 * SUM(CASE WHEN n_orders > 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_rate_pct
FROM customer_orders;

-- 6. Delivery performance vs review score
SELECT
    CASE WHEN o.order_delivered_customer_date <= o.order_estimated_delivery_date
         THEN 'On time' ELSE 'Late' END AS delivery,
    COUNT(*)                            AS reviews,
    ROUND(AVG(r.review_score), 2)       AS avg_review_score,
    ROUND(100.0 * AVG(CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END), 1) AS pct_bad_reviews
FROM orders o
JOIN order_reviews r ON r.order_id = o.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY 1;