select
    customer_id,
    first_name,
    last_initial,
    city,
    cast(signup_date as date) as signup_date
from {{ source('shop', 'raw_customers') }}
