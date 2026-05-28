
    
    

select
    refund_id as unique_field,
    count(*) as n_records

from "warehouse"."main_orders_staging"."stg_refunds_internal_pos"
where refund_id is not null
group by refund_id
having count(*) > 1


