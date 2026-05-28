

SELECT
    product_id
    , product_name
    , list_price_in_cents / 100.0 AS list_price
FROM "warehouse"."main_merchants_base"."base_products"