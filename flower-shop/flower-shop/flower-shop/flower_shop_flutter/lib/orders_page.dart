import 'package:flutter/material.dart';
import 'shop_api.dart';
import 'storefront_widgets.dart';

class OrdersPage extends StatefulWidget {
  const OrdersPage({
    super.key,
    required this.api,
    required this.onSignIn,
    required this.onShop,
    this.initialOrderId,
  });
  final String? initialOrderId;
  final ShopApi api;
  final Future<void> Function() onSignIn;
  final VoidCallback onShop;
  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  List<Map<String, dynamic>> orders = [];
  Map<String, dynamic>? detail;
  String? error, selectedId;
  String filter = 'All';
  bool loading = false;
  int generation = 0;
  static const statuses = {
    'OC': 'Created',
    'OB': 'Booked',
    'OT': 'In transit',
    'OS': 'Delivered',
    'CO': 'Cancelled',
  };

  @override
  void initState() {
    super.initState();
    if (widget.api.auth.isLoggedIn) load(widget.initialOrderId);
  }

  Future<void> load([String? id]) async {
    final request = ++generation;
    setState(() {
      loading = true;
      error = null;
      selectedId = id;
      detail = null;
    });
    try {
      if (id == null) {
        final result = await widget.api.orders();
        if (mounted && request == generation) setState(() => orders = result);
      } else {
        final result = await widget.api.orderDetail(id);
        if (mounted && request == generation) setState(() => detail = result);
      }
    } catch (e) {
      if (mounted && request == generation)
        setState(
          () => error = e is ShopException
              ? e.message
              : 'Unable to load orders. Please try again.',
        );
    } finally {
      if (mounted && request == generation) setState(() => loading = false);
    }
  }

  String date(dynamic value) {
    final parsed = DateTime.tryParse('$value')?.toLocal();
    if (parsed == null) return 'Not scheduled';
    String two(int n) => '$n'.padLeft(2, '0');
    return '${two(parsed.day)}/${two(parsed.month)}/${parsed.year} ${two(parsed.hour)}:${two(parsed.minute)}';
  }

  double number(dynamic value) => double.tryParse('$value') ?? 0;
  Widget info(String label, dynamic value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        const SizedBox(height: 4),
        SelectableText(value == null || '$value'.isEmpty ? '—' : '$value'),
      ],
    ),
  );
  Widget badge(dynamic status) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    color: status == 'CO'
        ? const Color(0xffffeeee)
        : status == 'OS'
        ? const Color(0xffeaf3e9)
        : paper,
    child: Text(
      statuses[status] ?? '$status',
      style: const TextStyle(fontSize: 12, color: ink),
    ),
  );
  Widget panel(List<Widget> children) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 20),
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(border: Border.all(color: line)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
  Widget summary(Map<String, dynamic> order, {bool open = true}) => panel([
    Wrap(
      spacing: 20,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        serif('Order #${order['id']}', size: 24),
        badge(order['status']),
      ],
    ),
    const SizedBox(height: 14),
    Wrap(
      spacing: 40,
      runSpacing: 12,
      children: [
        info('Placed on', date(order['createdAt'])),
        info('Estimated delivery', date(order['deliveryDate'])),
        info('Payment method', order['paymentMethod']),
        info(
          'Payment status',
          order['paymentStatus'] == 'Y' ? 'Paid' : 'Unpaid',
        ),
        info('Order total', money(number(order['totalAmount']))),
      ],
    ),
    if (open) ...[
      const SizedBox(height: 18),
      shopButton('View details', () => load('${order['id']}'), outline: true),
    ],
  ]);

  Widget details() {
    final order = Map<String, dynamic>.from(detail!['orderDetailInfor'] as Map);
    final recipient = Map<String, dynamic>.from(
      detail!['orderRecipientInfor'] as Map? ?? {},
    );
    final items = detail!['orderItems'] as List? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        summary(order, open: false),
        panel([
          serif('Delivery information', size: 24),
          const SizedBox(height: 12),
          if (recipient['name'] == null)
            paragraph('Delivery information has not been provided yet.')
          else ...[
            info('Recipient', recipient['name']),
            info('Phone', recipient['phone']),
            info('Delivery address', recipient['address']),
            info('Gift message / Notes', recipient['message']),
          ],
        ]),
        panel([
          serif('Your flowers', size: 24),
          const SizedBox(height: 16),
          if (items.isEmpty) paragraph('No items available for this order.'),
          for (final item in items) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 72,
                  height: 88,
                  child: ProductImage(
                    api: widget.api,
                    source: (item['imageUrls'] as List?)?.isNotEmpty == true
                        ? '${item['imageUrls'][0]}'
                        : '${item['imageUrl'] ?? ''}',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item['bouquetName'] ?? 'Flowers'}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Text('Quantity: ${item['quantity']}'),
                      if ((item['imageUrls'] as List? ?? []).length > 1)
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final url in (item['imageUrls'] as List).skip(
                              1,
                            ))
                              SizedBox(
                                width: 48,
                                height: 58,
                                child: ProductImage(
                                  api: widget.api,
                                  source: '$url',
                                ),
                              ),
                          ],
                        ),
                      Text('Unit price: ${money(number(item['price']))}'),
                      Text(
                        'Subtotal: ${money(number(item['price']) * number(item['quantity']))}',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 32),
          ],
          info('Total', money(number(order['totalAmount']))),
        ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = orders
        .where((order) => filter == 'All' || order['status'] == filter)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: paper,
          padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
          child: Column(
            children: [
              eyebrow('Your Rosebud account'),
              const SizedBox(height: 12),
              serif(
                selectedId == null ? 'My orders' : 'Order #$selectedId',
                size: 36,
                align: TextAlign.center,
              ),
              const SizedBox(height: 12),
              paragraph(
                'A little love, from our studio to your doorstep.',
                align: TextAlign.center,
              ),
            ],
          ),
        ),
        wrapContent(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: !widget.api.auth.isLoggedIn
                ? panel([
                    serif('Sign in to view your orders', size: 26),
                    const SizedBox(height: 12),
                    paragraph(
                      'Your order history is available in your account.',
                    ),
                    const SizedBox(height: 20),
                    shopButton('Sign in', () async {
                      await widget.onSignIn();
                      if (mounted && widget.api.auth.isLoggedIn) load();
                    }),
                  ])
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 16,
                        runSpacing: 12,
                        children: [
                          if (selectedId != null)
                            shopButton(
                              'Back to orders',
                              () => load(),
                              outline: true,
                            ),
                          shopButton(
                            'Refresh',
                            loading ? null : () => load(selectedId),
                            outline: true,
                          ),
                          if (selectedId == null)
                            DropdownButton<String>(
                              value: filter,
                              items: [
                                const DropdownMenuItem(
                                  value: 'All',
                                  child: Text('All statuses'),
                                ),
                                for (final entry in statuses.entries)
                                  DropdownMenuItem(
                                    value: entry.key,
                                    child: Text(entry.value),
                                  ),
                              ],
                              onChanged: (value) {
                                if (value != null)
                                  setState(() => filter = value);
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      if (loading)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(40),
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else if (error != null)
                        panel([
                          Text(
                            error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                          const SizedBox(height: 16),
                          shopButton('Try again', () => load(selectedId)),
                        ])
                      else if (detail != null)
                        details()
                      else if (visible.isEmpty)
                        panel([
                          const Icon(
                            Icons.local_florist_outlined,
                            size: 42,
                            color: pink,
                          ),
                          const SizedBox(height: 16),
                          serif(
                            orders.isEmpty
                                ? 'Your story is just beginning'
                                : 'No matching orders',
                            size: 26,
                          ),
                          const SizedBox(height: 12),
                          paragraph(
                            orders.isEmpty
                                ? 'Your placed orders will appear here.'
                                : 'Try choosing a different status.',
                          ),
                          const SizedBox(height: 20),
                          shopButton('Explore flowers', widget.onShop),
                        ])
                      else
                        ...visible.map((order) => summary(order)),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}
