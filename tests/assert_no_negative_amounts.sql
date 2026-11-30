-- Prices, quantities and payments must never be negative.
select 'order_line' as source, order_item_id as id, line_amount as amount
from {{ ref('int_order_items_priced') }}
where line_amount < 0 or quantity <= 0

union all

select 'payment' as source, payment_id as id, amount
from {{ ref('stg_payments') }}
where amount < 0
