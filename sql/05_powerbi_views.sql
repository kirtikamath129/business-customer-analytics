-- =====================================================
-- 05 Views for the Power BI dashboard
-- =====================================================

-- Order-level fact table (delivered orders)
-- Payments and reviews are aggregated per order FIRST, to avoid
-- duplicating rows when an order has several payments or reviews.
CREATE OR REPLACE VIEW vw_orders AS
WITH pay AS (
    SELECT order_id, SUM(payment_value) AS order_revenue
    FROM order_payments
    GROUP BY order_id
),
rev AS (
    SELECT order_id, ROUND(AVG(review_score), 1) AS review_score
    FROM order_reviews
    GROUP BY order_id
)
SELECT
    o.order_id,
    c.customer_unique_id,
    c.customer_state,
    o.order_purchase_timestamp::date AS order_date,
    pay.order_revenue,
    rev.review_score,
    o.order_delivered_customer_date::date - o.order_purchase_timestamp::date AS delivery_days,
    CASE WHEN o.order_delivered_customer_date <= o.order_estimated_delivery_date
         THEN 'On time' ELSE 'Late' END AS delivery_status
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
LEFT JOIN pay    ON pay.order_id  = o.order_id
LEFT JOIN rev    ON rev.order_id  = o.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL;

-- Item-level table with English category names
CREATE OR REPLACE VIEW vw_order_items AS
SELECT
    i.order_id,
    i.order_item_id,
    COALESCE(t.product_category_name_english, pr.product_category_name, 'unknown') AS category,
    i.price,
    i.freight_value,
    s.seller_state
FROM order_items i
JOIN orders o    ON o.order_id    = i.order_id
JOIN products pr ON pr.product_id = i.product_id
JOIN sellers s   ON s.seller_id   = i.seller_id
LEFT JOIN category_translation t ON t.product_category_name = pr.product_category_name
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL;

-- Check
SELECT COUNT(*) AS orders, ROUND(SUM(order_revenue), 2) AS revenue FROM vw_orders;