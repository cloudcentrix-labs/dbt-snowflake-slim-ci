with order_totals as (

    select
        order_id,
        count(*) as line_count,
        sum(line_amount) as order_total
    from {{ ref('int_order_items_priced') }}
    group by order_id

)

select
    orders.order_id,
    orders.customer_id,
    orders.order_date,
    orders.status,
    order_totals.line_count,
    order_totals.order_total,
    coalesce(payments.payment_total, 0) as payment_total,
    coalesce(payments.payment_count, 0) as payment_count,
    case
        when coalesce(payments.payment_total, 0) >= order_totals.order_total then true
        else false
    end as is_fully_paid
from {{ ref('stg_orders') }} as orders
inner join order_totals
    on orders.order_id = order_totals.order_id
left join {{ ref('int_order_payments') }} as payments
    on orders.order_id = payments.order_id
