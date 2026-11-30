-- Every order that has left the warehouse must be paid in full, to the cent.
-- Returns the orders that break the rule; the test passes when none do.
select
    order_id,
    status,
    order_total,
    payment_total
from {{ ref('fct_orders') }}
where status in ('shipped', 'completed', 'returned')
  and payment_total <> order_total
