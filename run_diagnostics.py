#!/usr/bin/env python3
"""Run diagnostic queries against warehouse.duckdb and display results."""

import duckdb
from pathlib import Path

DB_PATH = Path(__file__).resolve().parent / "warehouse.duckdb"

QUERIES = {
    "1_order_fact_summary": """
SELECT
    'order_fact' AS source
    , COUNT(*) AS total_orders
    , COUNT(DISTINCT CASE WHEN is_test != 'true' THEN order_id END) AS real_merchant_orders
    , ROUND(SUM(CASE WHEN is_test != 'true' THEN COALESCE(revenue, 0) ELSE 0 END), 2) AS gross_revenue
    , ROUND(SUM(CASE WHEN is_test != 'true' THEN COALESCE(cancelled_revenue, 0) ELSE 0 END), 2) AS cancelled_revenue
    , ROUND(SUM(CASE WHEN is_test != 'true' THEN COALESCE(refund_amount_shopify, 0) + COALESCE(refund_amount_stripe, 0) + COALESCE(refund_amount_internal_pos, 0) ELSE 0 END), 2) AS total_refunds
    , ROUND(SUM(CASE WHEN is_test != 'true' THEN COALESCE(net_revenue, 0) ELSE 0 END), 2) AS net_revenue
FROM main_orders_dw.order_fact;
""",
    "2_raw_line_items": """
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
""",
    "3_order_status_check": """
SELECT
    'order_status_check' AS source
    , COUNT(*) AS total_orders
    , COUNT(CASE WHEN order_status IN ('shipped', 'partially_shipped') THEN 1 END) AS shippable_orders
    , COUNT(CASE WHEN order_status = 'pending' THEN 1 END) AS pending_orders
    , COUNT(CASE WHEN order_status = 'cancelled' THEN 1 END) AS cancelled_orders
    , COUNT(CASE WHEN order_status = 'partially_cancelled' THEN 1 END) AS partially_cancelled_orders
FROM main_orders_staging.stg_orders
WHERE is_test != 'true';
""",
    "4_merchant_join_check": """
SELECT
    COUNT(*) AS orders_total
    , COUNT(DISTINCT CASE WHEN EXISTS (SELECT 1 FROM main_merchants_lookup.lkp_merchants m WHERE m.merchant_id = o.merchant_id) THEN o.order_id END) AS orders_with_merchant
    , COUNT(DISTINCT CASE WHEN NOT EXISTS (SELECT 1 FROM main_merchants_lookup.lkp_merchants m WHERE m.merchant_id = o.merchant_id) THEN o.order_id END) AS orders_missing_merchant
FROM main_orders_staging.stg_orders o
WHERE o.is_test != 'true';
""",
    "5_line_status_breakdown": """
SELECT
    line_status
    , COUNT(*) AS line_count
    , ROUND(SUM(quantity * unit_price), 2) AS total_revenue
FROM main_orders_staging.stg_line_items
WHERE order_id IN (SELECT order_id FROM main_orders_staging.stg_orders WHERE is_test != 'true')
GROUP BY line_status
ORDER BY total_revenue DESC;
""",
    "6_reconciliation": """
SELECT
    'order_fact_revenue' AS metric
    , ROUND(SUM(CASE WHEN is_test != 'true' THEN COALESCE(revenue, 0) ELSE 0 END), 2) AS amount
FROM main_orders_dw.order_fact
UNION ALL
SELECT
    'raw_line_revenue' AS metric
    , ROUND(SUM(li.quantity * li.unit_price), 2) AS amount
FROM main_orders_staging.stg_line_items li
JOIN main_orders_staging.stg_orders o ON o.order_id = li.order_id
WHERE o.is_test != 'true'
UNION ALL
SELECT
    'stripe_captures' AS metric
    , 12989886.01 AS amount
UNION ALL
SELECT
    'gap_to_stripe' AS metric
    , 12989886.01 - ROUND(SUM(CASE WHEN is_test != 'true' THEN COALESCE(net_revenue, 0) ELSE 0 END), 2) AS amount
FROM main_orders_dw.order_fact;
"""
}

def main():
    if not DB_PATH.exists():
        print(f"ERROR: warehouse.duckdb not found at {DB_PATH}")
        print("Run `make setup` first.")
        return
    
    con = duckdb.connect(str(DB_PATH), read_only=True)
    try:
        for query_name, query in QUERIES.items():
            print(f"\n{'='*80}")
            print(f"QUERY: {query_name.replace('_', ' ').title()}")
            print('='*80)
            result = con.execute(query).fetchall()
            columns = [desc[0] for desc in con.description]
            
            # Print header
            print(" | ".join(f"{col:20}" for col in columns))
            print("-" * (len(columns) * 22))
            
            # Print rows
            for row in result:
                print(" | ".join(f"{str(val):20}" for val in row))
    finally:
        con.close()

if __name__ == "__main__":
    main()
