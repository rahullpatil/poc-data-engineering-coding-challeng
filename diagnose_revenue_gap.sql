-- Diagnostic query suite for revenue reconciliation gap (DATA-123)

-- Query 1: Order Fact Summary (what we're reporting)
SELECT
    'order_fact' AS source
    , COUNT(*) AS total_orders
    , COUNT(DISTINCT CASE WHEN is_test != 'true' THEN order_id END) AS real_merchant_orders
    , ROUND(SUM(CASE WHEN is_test != 'true' THEN COALESCE(revenue, 0) ELSE 0 END), 2) AS gross_revenue
    , ROUND(SUM(CASE WHEN is_test != 'true' THEN COALESCE(cancelled_revenue, 0) ELSE 0 END), 2) AS cancelled_revenue
    , ROUND(SUM(CASE WHEN is_test != 'true' THEN COALESCE(refund_amount_shopify, 0) + COALESCE(refund_amount_stripe, 0) + COALESCE(refund_amount_internal_pos, 0) ELSE 0 END), 2) AS total_refunds
    , ROUND(SUM(CASE WHEN is_test != 'true' THEN COALESCE(net_revenue, 0) ELSE 0 END), 2) AS net_revenue
FROM main_orders_dw.order_fact;

-- Query 2: Raw line items aggregation (source of truth)
SELECT
    'raw_line_items' AS source
    , COUNT(*) AS total_line_items
    , COUNT(DISTINCT li.order_id) AS orders_with_lines
    , ROUND(SUM(li.quantity * li.unit_price), 2) AS total_line_revenue
    , ROUND(SUM(CASE WHEN li.line_status = 'cancelled' THEN li.quantity * li.unit_price ELSE 0 END), 2) AS cancelled_line_revenue
    , ROUND(SUM(CASE WHEN li.line_status != 'cancelled' THEN li.quantity * li.unit_price ELSE 0 END), 2) AS non_cancelled_line_revenue
FROM main_orders_staging.stg_line_items AS li
JOIN main_orders_staging.stg_orders AS o
    ON o.order_id = li.order_id
WHERE o.is_test != 'true';

-- Query 3: Test order status filtering
SELECT
    'order_status_check' AS source
    , COUNT(*) AS total_orders
    , COUNT(CASE WHEN order_status IN ('shipped', 'partially_shipped') THEN 1 END) AS shippable_orders
    , COUNT(CASE WHEN order_status = 'pending' THEN 1 END) AS pending_orders
    , COUNT(CASE WHEN order_status = 'cancelled' THEN 1 END) AS cancelled_orders
    , COUNT(CASE WHEN order_status = 'partially_cancelled' THEN 1 END) AS partially_cancelled_orders
FROM main_orders_staging.stg_orders
WHERE is_test != 'true';

-- Query 4: Merchant join completeness
SELECT
    'merchant_join_check' AS source
    , COUNT(*) AS orders_total
    , COUNT(DISTINCT CASE WHEN EXISTS (SELECT 1 FROM main_merchants_lookup.lkp_merchants m WHERE m.merchant_id = o.merchant_id) THEN o.order_id END) AS orders_with_merchant
    , COUNT(DISTINCT CASE WHEN NOT EXISTS (SELECT 1 FROM main_merchants_lookup.lkp_merchants m WHERE m.merchant_id = o.merchant_id) THEN o.order_id END) AS orders_missing_merchant
FROM main_orders_staging.stg_orders o
WHERE o.is_test != 'true';

-- Query 5: Line-level revenue breakdown by status
SELECT
    line_status
    , COUNT(*) AS line_count
    , ROUND(SUM(quantity * unit_price), 2) AS total_revenue
FROM main_orders_staging.stg_line_items
WHERE order_id IN (SELECT order_id FROM main_orders_staging.stg_orders WHERE is_test != 'true')
GROUP BY line_status
ORDER BY total_revenue DESC;

-- Query 6: Order-level reconciliation (order_fact vs raw)
SELECT
    'reconciliation' AS check_type
    , ROUND(SUM(CASE WHEN is_test != 'true' THEN COALESCE(revenue, 0) ELSE 0 END), 2) AS order_fact_revenue
    , ROUND(
        (SELECT SUM(li.quantity * li.unit_price) FROM main_orders_staging.stg_line_items li
         JOIN main_orders_staging.stg_orders o ON o.order_id = li.order_id
         WHERE o.is_test != 'true'),
        2
    ) AS raw_line_revenue
    , ROUND(
        SUM(CASE WHEN is_test != 'true' THEN COALESCE(revenue, 0) ELSE 0 END) -
        (SELECT SUM(li.quantity * li.unit_price) FROM main_orders_staging.stg_line_items li
         JOIN main_orders_staging.stg_orders o ON o.order_id = li.order_id
         WHERE o.is_test != 'true'),
        2
    ) AS discrepancy
FROM main_orders_dw.order_fact;
