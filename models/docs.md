{% docs order_status %}
Where the order is in its life cycle.

| status    | meaning                                         |
|-----------|-------------------------------------------------|
| placed    | Order received, not yet paid or shipped.        |
| shipped   | Paid and handed to the courier.                 |
| completed | Delivered to the customer.                      |
| returned  | Sent back by the customer after delivery.       |
{% enddocs %}

{% docs payment_method %}
How the customer paid: `card`, `eft` (electronic funds transfer) or `voucher`.
An order paid partly by voucher has a second payment for the balance.
{% enddocs %}
