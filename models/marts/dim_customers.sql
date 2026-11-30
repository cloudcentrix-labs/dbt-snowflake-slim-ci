with customer_orders as (

    select
        customer_id,
        min(order_date) as first_order_date,
        max(order_date) as most_recent_order_date,
        count(*) as number_of_orders,
        sum(case when status <> 'returned' then payment_total else 0 end) as lifetime_value
    from {{ ref('fct_orders') }}
    group by customer_id

)

select
    customers.customer_id,
    customers.first_name,
    customers.last_initial,
    customers.city,
    customers.signup_date,
    customer_orders.first_order_date,
    customer_orders.most_recent_order_date,
    {{ dbt.datediff('customer_orders.first_order_date', 'customer_orders.most_recent_order_date', 'day') }} as days_as_active_customer,
    coalesce(customer_orders.number_of_orders, 0) as number_of_orders,
    coalesce(customer_orders.lifetime_value, 0) as lifetime_value
from {{ ref('stg_customers') }} as customers
left join customer_orders
    on customers.customer_id = customer_orders.customer_id
