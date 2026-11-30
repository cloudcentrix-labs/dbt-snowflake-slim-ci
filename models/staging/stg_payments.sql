select
    payment_id,
    order_id,
    lower(payment_method) as payment_method,
    {{ cents_to_rand('amount_cents') }} as amount,
    cast(payment_date as date) as payment_date
from {{ source('shop', 'raw_payments') }}
