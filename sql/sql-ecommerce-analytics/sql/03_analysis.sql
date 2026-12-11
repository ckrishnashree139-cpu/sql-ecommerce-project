-- =========================================================
-- E-Commerce Sales Analytics : Business Questions
-- Each block starts with "-- @query: <name>" (used by run_analysis.py)
-- =========================================================

-- @query: q01_kpi_summary
-- Q1. Headline KPIs: revenue, orders, customers, AOV, return & cancel rates
SELECT
    (SELECT ROUND(SUM(net_revenue), 2) FROM v_sales)                         AS total_revenue,
    (SELECT COUNT(DISTINCT order_id)  FROM v_sales)                          AS delivered_orders,
    (SELECT COUNT(DISTINCT customer_id) FROM v_sales)                        AS active_customers,
    (SELECT ROUND(SUM(net_revenue) / COUNT(DISTINCT order_id), 2) FROM v_sales) AS avg_order_value,
    ROUND(100.0 * SUM(status = 'Returned')  / COUNT(*), 2)                   AS return_rate_pct,
    ROUND(100.0 * SUM(status = 'Cancelled') / COUNT(*), 2)                   AS cancel_rate_pct
FROM orders;

-- @query: q02_monthly_revenue_mom_growth
-- Q2. Monthly revenue with month-over-month growth and running total (LAG + SUM OVER)
WITH monthly AS (
    SELECT order_month, ROUND(SUM(net_revenue), 2) AS revenue
    FROM   v_sales
    GROUP  BY order_month
)
SELECT  order_month,
        revenue,
        LAG(revenue) OVER (ORDER BY order_month)                                   AS prev_month,
        ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY order_month))
              / LAG(revenue) OVER (ORDER BY order_month), 2)                       AS mom_growth_pct,
        ROUND(SUM(revenue) OVER (ORDER BY order_month), 2)                         AS running_total
FROM    monthly
ORDER   BY order_month;

-- @query: q03_category_share
-- Q3. Revenue share by category (window over aggregate)
SELECT  category,
        ROUND(SUM(net_revenue), 2)                                         AS revenue,
        SUM(quantity)                                                      AS units_sold,
        ROUND(100.0 * SUM(net_revenue) / SUM(SUM(net_revenue)) OVER (), 2) AS revenue_share_pct
FROM    v_sales
GROUP   BY category
ORDER   BY revenue DESC;

-- @query: q04_top_product_per_category
-- Q4. Best-selling product in each category (DENSE_RANK)
WITH ranked AS (
    SELECT  category, product_name,
            ROUND(SUM(net_revenue), 2) AS revenue,
            DENSE_RANK() OVER (PARTITION BY category ORDER BY SUM(net_revenue) DESC) AS rnk
    FROM    v_sales
    GROUP   BY category, product_name
)
SELECT category, product_name, revenue
FROM   ranked
WHERE  rnk = 1
ORDER  BY revenue DESC;

-- @query: q05_top10_customers
-- Q5. Top 10 customers by lifetime value
SELECT  c.customer_id, c.customer_name, c.city,
        COUNT(DISTINCT s.order_id)  AS orders,
        ROUND(SUM(s.net_revenue), 2) AS lifetime_value
FROM    v_sales s
JOIN    customers c ON c.customer_id = s.customer_id
GROUP   BY c.customer_id
ORDER   BY lifetime_value DESC
LIMIT   10;

-- @query: q06_pareto_revenue_concentration
-- Q6. Pareto check: what % of revenue comes from the top 20% of customers?
WITH cust AS (
    SELECT customer_id, SUM(net_revenue) AS rev
    FROM   v_sales GROUP BY customer_id
), ranked AS (
    SELECT rev, NTILE(5) OVER (ORDER BY rev DESC) AS quintile FROM cust
)
SELECT  quintile,
        COUNT(*)                                            AS customers,
        ROUND(SUM(rev), 2)                                  AS revenue,
        ROUND(100.0 * SUM(rev) / SUM(SUM(rev)) OVER (), 2)  AS revenue_share_pct
FROM    ranked
GROUP   BY quintile
ORDER   BY quintile;

-- @query: q07_rfm_segmentation
-- Q7. RFM segmentation (Recency, Frequency, Monetary scored 1-5 with NTILE)
WITH base AS (
    SELECT  customer_id,
            julianday('2026-07-01') - julianday(MAX(order_date)) AS recency_days,
            COUNT(DISTINCT order_id)                             AS frequency,
            SUM(net_revenue)                                     AS monetary
    FROM    v_sales
    GROUP   BY customer_id
), scored AS (
    SELECT  *,
            NTILE(5) OVER (ORDER BY recency_days DESC) AS r,
            NTILE(5) OVER (ORDER BY frequency)         AS f,
            NTILE(5) OVER (ORDER BY monetary)          AS m
    FROM    base
), seg AS (
    SELECT  *,
            CASE
                WHEN r >= 4 AND f >= 4 AND m >= 4 THEN 'Champions'
                WHEN r >= 3 AND f >= 3            THEN 'Loyal'
                WHEN r >= 4 AND f <= 2            THEN 'New / Promising'
                WHEN r <= 2 AND f >= 3            THEN 'At Risk'
                WHEN r <= 2 AND f <= 2            THEN 'Hibernating'
                ELSE 'Needs Attention'
            END AS segment
    FROM    scored
)
SELECT  segment,
        COUNT(*)                         AS customers,
        ROUND(AVG(recency_days), 1)      AS avg_recency_days,
        ROUND(AVG(frequency), 2)         AS avg_orders,
        ROUND(SUM(monetary), 2)          AS revenue
FROM    seg
GROUP   BY segment
ORDER   BY revenue DESC;

-- @query: q08_repeat_purchase_rate
-- Q8. Repeat purchase rate and avg days between orders (LAG on dates)
WITH gaps AS (
    SELECT  customer_id,
            julianday(order_date)
              - julianday(LAG(order_date) OVER (PARTITION BY customer_id ORDER BY order_date)) AS gap_days
    FROM    (SELECT DISTINCT customer_id, order_id, order_date FROM v_sales)
), per_cust AS (
    SELECT customer_id, COUNT(*) AS orders FROM
           (SELECT DISTINCT customer_id, order_id FROM v_sales) GROUP BY customer_id
)
SELECT  (SELECT COUNT(*) FROM per_cust)                                         AS buyers,
        (SELECT COUNT(*) FROM per_cust WHERE orders > 1)                        AS repeat_buyers,
        ROUND(100.0 * (SELECT COUNT(*) FROM per_cust WHERE orders > 1)
              / (SELECT COUNT(*) FROM per_cust), 2)                             AS repeat_rate_pct,
        ROUND((SELECT AVG(gap_days) FROM gaps WHERE gap_days IS NOT NULL), 1)   AS avg_days_between_orders;

-- @query: q09_cohort_retention
-- Q9. Quarterly cohort retention: % of each first-purchase cohort active in later quarters
WITH orders_q AS (
    SELECT DISTINCT customer_id,
           (CAST(strftime('%Y', order_date) AS INT) * 4
             + (CAST(strftime('%m', order_date) AS INT) - 1) / 3) AS q_idx
    FROM   v_sales
), first_q AS (
    SELECT customer_id, MIN(q_idx) AS cohort_idx FROM orders_q GROUP BY customer_id
), activity AS (
    SELECT f.cohort_idx, o.q_idx - f.cohort_idx AS quarter_offset, COUNT(DISTINCT o.customer_id) AS active
    FROM   orders_q o JOIN first_q f USING (customer_id)
    GROUP  BY f.cohort_idx, quarter_offset
)
SELECT  (cohort_idx / 4) || '-Q' || (cohort_idx % 4 + 1)                           AS cohort,
        MAX(CASE WHEN quarter_offset = 0 THEN active END)                          AS cohort_size,
        ROUND(100.0 * MAX(CASE WHEN quarter_offset = 1 THEN active END)
              / MAX(CASE WHEN quarter_offset = 0 THEN active END), 1)              AS q1_retention_pct,
        ROUND(100.0 * MAX(CASE WHEN quarter_offset = 2 THEN active END)
              / MAX(CASE WHEN quarter_offset = 0 THEN active END), 1)              AS q2_retention_pct,
        ROUND(100.0 * MAX(CASE WHEN quarter_offset = 3 THEN active END)
              / MAX(CASE WHEN quarter_offset = 0 THEN active END), 1)              AS q3_retention_pct
FROM    activity
GROUP   BY cohort_idx
ORDER   BY cohort_idx;

-- @query: q10_city_performance
-- Q10. City performance with revenue rank and revenue per customer
SELECT  c.city,
        COUNT(DISTINCT s.customer_id)                                    AS customers,
        ROUND(SUM(s.net_revenue), 2)                                     AS revenue,
        ROUND(SUM(s.net_revenue) / COUNT(DISTINCT s.customer_id), 2)     AS revenue_per_customer,
        RANK() OVER (ORDER BY SUM(s.net_revenue) DESC)                   AS revenue_rank
FROM    v_sales s
JOIN    customers c ON c.customer_id = s.customer_id
GROUP   BY c.city
ORDER   BY revenue_rank;

-- @query: q11_return_rate_by_category
-- Q11. Which categories get returned most? (conditional aggregation)
SELECT  p.category,
        COUNT(DISTINCT o.order_id)                                                   AS orders,
        COUNT(DISTINCT CASE WHEN o.status = 'Returned' THEN o.order_id END)          AS returned_orders,
        ROUND(100.0 * COUNT(DISTINCT CASE WHEN o.status = 'Returned' THEN o.order_id END)
              / COUNT(DISTINCT o.order_id), 2)                                       AS return_rate_pct
FROM    orders o
JOIN    order_items oi ON oi.order_id = o.order_id
JOIN    products p     ON p.product_id = oi.product_id
GROUP   BY p.category
ORDER   BY return_rate_pct DESC;

-- @query: q12_discount_impact
-- Q12. Does discounting lift basket size? Revenue and units by discount band
SELECT  CASE WHEN oi.discount_pct = 0    THEN '0%'
             WHEN oi.discount_pct <= 0.10 THEN '5-10%'
             ELSE '15-20%' END                                   AS discount_band,
        COUNT(*)                                                  AS line_items,
        ROUND(AVG(oi.quantity), 2)                                AS avg_units_per_line,
        ROUND(SUM(oi.quantity * oi.unit_price * oi.discount_pct), 2) AS discount_given,
        ROUND(SUM(oi.quantity * oi.unit_price * (1 - oi.discount_pct)), 2) AS net_revenue
FROM    order_items oi
JOIN    orders o ON o.order_id = oi.order_id AND o.status = 'Delivered'
GROUP   BY discount_band
ORDER   BY MIN(oi.discount_pct);
