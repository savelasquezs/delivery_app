import 'dart:async';

import 'package:dio/dio.dart';
import 'package:delivery_app/features/available/data/branch_presence_verifier.dart';
import 'package:delivery_app/features/available/presentation/available_notifier.dart';
import 'package:delivery_app/features/available/presentation/available_screen.dart';
import 'package:delivery_app/features/orders/data/order_repository.dart';
import 'package:delivery_app/features/orders/models/order_models.dart';
import 'package:delivery_app/features/routing/delivery_routing_models.dart';
import 'package:delivery_app/features/routing/delivery_routing_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Orders extends Fake implements OrderRepository {
  @override
  Future<List<Order>> getAvailableOrders(
          {int? branchId, CancelToken? cancelToken}) async =>
      [
        Order(
            id: 21,
            status: OrderStatus.ready,
            type: 'delivery',
            createdAt: DateTime.utc(2026, 10, 18),
            total: 1000,
            items: const [],
            branchId: 1,
            addressDescription: 'Calle 21',
            neighborhoodName: 'Barrio')
      ];
}

class _Presence extends Fake implements BranchPresenceVerifier {}

class _Routes extends Fake implements DeliveryRoutingRepository {
  @override
  Future<DeliveryRoutingPlan> getPlan() async => DeliveryRoutingPlan(
      id: 1,
      version: 1,
      availableNow: 1,
      availableSoon: 0,
      warning: null,
      proposals: [],
      unroutedOrders: []);
}

class _Notifier extends AvailableNotifier {
  _Notifier() : super(_Orders(), _Presence(), _Routes(), null, null, null, 50);

  final checks = <Completer<List<Order>>>[];

  @override
  Future<List<Order>> pendingBeforeNextRoute() {
    final check = Completer<List<Order>>();
    checks.add(check);
    return check.future;
  }
}

Future<_Notifier> _mount(WidgetTester tester) async {
  final notifier = _Notifier();
  await tester.pumpWidget(ProviderScope(
      overrides: [availableNotifierProvider.overrideWith((ref) => notifier)],
      child: const MaterialApp(home: AvailableScreen())));
  await tester.pumpAndSettle();
  await tester.tap(find.text('#21'));
  await tester.pumpAndSettle();
  return notifier;
}

void main() {
  testWidgets('rapid taps perform one previous-route check and one dialog',
      (tester) async {
    final notifier = await _mount(tester);
    final button = find.byType(FloatingActionButton);
    await tester.tap(button);
    // A second tap can arrive before the disabled button is rebuilt.
    await tester.tap(button);
    await tester.pump();
    expect(notifier.checks, hasLength(1));
    expect(tester.widget<FloatingActionButton>(button).onPressed, isNull);
    notifier.checks.single.complete([]);
    await tester.pumpAndSettle();
    expect(find.text('Confirmar asignación'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(tester.widget<FloatingActionButton>(button).onPressed, isNotNull);
    await tester.tap(button);
    await tester.pump();
    expect(notifier.checks, hasLength(2));
    notifier.checks.last.complete([]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a failed previous-route check releases the confirmation guard',
      (tester) async {
    final notifier = await _mount(tester);
    final button = find.byType(FloatingActionButton);
    await tester.tap(button);
    await tester.pump();
    notifier.checks.single.completeError(StateError('Offline'));
    await tester.pumpAndSettle();
    expect(tester.widget<FloatingActionButton>(button).onPressed, isNotNull);
    expect(find.text('Confirmar asignación'), findsNothing);
    await tester.tap(button);
    await tester.pump();
    expect(notifier.checks, hasLength(2));
    notifier.checks.last.complete([]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
