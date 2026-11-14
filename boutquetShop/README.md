# Bouquet Shop backend

## Checkout (cash and simulated card)

`POST /api/v1/order/checkout` requires `Authorization: Bearer <token>` and JSON:

```json
{
  "paymentMethod": "By Cash",
  "recipient": {
    "name": "Test Customer",
    "address": "123 Flower Street, Hanoi",
    "phone": "0901234567",
    "message": "Happy birthday"
  }
}
```

For simulated card payment, use `paymentMethod: "Credit Card"` and add
`simulationResult: "APPROVED"` or `"DECLINED"`. No real card details are collected
and no real money is charged. This flow is intended for the school project.
Set `payment.card.simulation-enabled=false` to disable simulated card payments.

A successful response uses `code: 20000` and contains `data.orderId`,
`totalAmount`, `status`, `paymentMethod`, `paymentStatus`, and `simulatedPayment`.
Cash orders use `paymentStatus: "N"` (pay on delivery); approved simulated cards
use `"Y"`. Both create a booked order (`status: "OB"`). Business failures use
`code: 10000` with a message. Unauthenticated requests return HTTP 401.

The server reads the signed-in customer's cart and current active product prices;
it never accepts a total, price, customer ID or paid status from the client.
Saving the order, its lines and recipient, and clearing the cart are one transaction.
A declined card or persistence failure keeps the cart. A cart lock serializes
checkout requests for that cart; submitting again after success sees an empty cart.

The existing `/order/submit` and `/order/edit/booking` endpoints remain available.
The legacy `/order/edit/paid` endpoint now requires form fields `id` and
`simulationResult=APPROVED`; it checks ownership, order state and card method.
Use `/order/checkout` for the storefront's complete checkout flow.

### Try it in Flutter

Sign in, add flowers, open Cart, and choose Proceed to checkout. Fill in the
recipient details, select Cash on delivery or Card (simulation), confirm the
details and place the order. With Card selected, choose Declined to test keeping
the cart, then Approved to retry. The confirmation shows the saved order ID and
server total. Card approval is explicitly labeled as a simulation.

### Tests

```powershell
./mvnw.cmd '-Dtest=CatalogSecurityTests,CheckoutServiceTests' test
```

Run `flutter test` in `flower-shop/flower-shop/flower-shop/flower_shop_flutter`
from the repository root. Checkout integration tests use an isolated H2 database.