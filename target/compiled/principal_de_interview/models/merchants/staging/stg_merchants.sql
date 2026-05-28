

SELECT
    merchant_id
    , merchant_name
    , customer_type
    , tier
    , CAST(merchant_created_at AS timestamp) AS merchant_created_at
FROM "warehouse"."main_merchants_base"."base_merchants"