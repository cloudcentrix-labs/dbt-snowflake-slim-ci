select
    order_id,
    count(*) as payment_count,
    sum(amount) as payment_total,
    max(payment_date) as last_payment_date
from {{ ref('stg_payments') }}
group by order_id
