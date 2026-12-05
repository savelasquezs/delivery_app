import 'package:delivery_app/core/orders/route_order_helpers.dart';
import 'package:delivery_app/features/orders/models/order_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final orderJson = <String, dynamic>{
    'id': 1,
    'type': 'delivery',
    'status': 'onTheWay',
    'createdAt': '2026-12-03T19:45:47Z',
    'total': 378000,
    'paidInStoreCash': true,
    'paidInStoreCashAmount': 3000,
    'bankPayments': [
      {'amount': 50000, 'sourceReservationDepositId': 56},
    ],
    'reservationDeposits': [
      {'id': 56, 'amount': 50000},
      {
        'id': 57,
        'amount': 3000,
        'isEffective': true,
        'cashAppliedToOrder': true,
      },
    ],
  };

  test('partial branch cash and a linked transfer leave 325000 to collect', () {
    final order = Order.fromJson(orderJson);
    expect(order.cashToCollectOnDelivery, 325000);
    expect(order.showYaPagoMessage, isFalse);
    expect(Order.fromJson(order.rawJson).cashToCollectOnDelivery, 325000);
    expect(order.copyWithAddressFields().cashToCollectOnDelivery, 325000);
  });

  test('the combination of cash and transfer can cover the full order', () {
    for (final cashAmount in [328000, null]) {
      final order =
          Order.fromJson({...orderJson, 'paidInStoreCashAmount': cashAmount});
      expect(order.cashToCollectOnDelivery, 0);
      expect(order.showYaPagoMessage, isTrue);
    }
  });

  test('counts unlinked deposits and ignores settlements and reversed apps',
      () {
    final order = Order.fromJson({
      ...orderJson,
      'bankPayments': [
        ...orderJson['bankPayments'] as List,
        {'amount': 20000, 'isAppSettlement': true},
      ],
      'appPayments': [
        {'amount': 10000, 'sourceReservationDepositId': 58},
        {'amount': 15000, 'isReversed': true},
      ],
      'reservationDeposits': [
        ...orderJson['reservationDeposits'] as List,
        {'id': 58, 'amount': 10000, 'appId': 1},
        {'id': 59, 'amount': 5000, 'isEffective': true},
      ],
    });
    expect(order.cashToCollectOnDelivery, 310000);

    final updated = Order.fromJson({
      ...order.rawJson,
      'reservationDeposits': [
        ...(order.rawJson['reservationDeposits'] as List).take(3),
        {'id': 59, 'amount': 6000, 'isEffective': true},
      ],
    });
    expect(routeOrderHasSameContent(order, updated), isFalse);
  });
}
