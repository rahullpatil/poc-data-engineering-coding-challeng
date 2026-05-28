
    
    

select
    line_item_id as unique_field,
    count(*) as n_records

from "warehouse"."main_orders_dw"."order_line_fact"
where line_item_id is not null
group by line_item_id
having count(*) > 1


