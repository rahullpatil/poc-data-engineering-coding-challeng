

SELECT
    shipment_id
    , order_id
    , CAST(shipped_at AS timestamp) AS shipped_at
FROM "warehouse"."main_orders_base"."base_shipments"