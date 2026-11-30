select
    product_id,
    product_name,
    category,
    {{ cents_to_rand('unit_price_cents') }} as unit_price
from {{ source('shop', 'raw_products') }}
