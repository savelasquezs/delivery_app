import 'dart:async';

import 'package:delivery_app/core/api/api_constants.dart';
import 'package:delivery_app/core/api/dio_client.dart';
import 'package:delivery_app/features/orders/data/order_repository.dart';
import 'package:delivery_app/features/orders/models/order_models.dart';
import 'package:delivery_app/features/route/presentation/widgets/delivery_order_detail_sheet.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _PendingDetailClient extends Fake implements DioClient {
  final tokens = <CancelToken?>[];
  final paths = <String>[];
  final response = Completer<Map<String, dynamic>>();

  @override
  Future<T> get<T>(String path, {
    Map<String, dynamic>? queryParameters,
    T Function(dynamic)? fromJson,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    paths.add(path);
    tokens.add(cancelToken);
    final data = await Future.any<Map<String, dynamic>>([
      response.future,
      if (cancelToken != null)
        cancelToken.whenCancel.then<Map<String, dynamic>>((error) => throw error),
    ]);
    return fromJson!(data);
  }
}

void main() {
  testWidgets('closing a pending detail cancels its GET; reopening uses a new token',
      (tester) async {
    final client = _PendingDetailClient();
    final order = Order.fromJson({
      'id': 12,
      'branchId': 1,
      'type': 'delivery',
      'status': 'onTheWay',
      'total': 30000,
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        orderRepositoryProvider.overrideWithValue(OrderRepository(client)),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(builder: (context, ref, _) => TextButton(
            onPressed: () => showDeliveryOrderDetailSheet(
              context: context,
              ref: ref,
              initialOrder: order,
            ),
            child: const Text('Abrir detalle'),
          )),
        ),
      ),
    ));

    Future<void> open() async {
      await tester.tap(find.text('Abrir detalle'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> close() async {
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
    }

    await open();
    expect(client.paths, [ApiConstants.orderWithDetails(12)]);
    final first = client.tokens.single!;
    expect(first.isCancelled, isFalse);

    await close();
    expect(first.isCancelled, isTrue);
    expect(tester.takeException(), isNull);

    await open();
    expect(client.paths, List.filled(2, ApiConstants.orderWithDetails(12)));
    final second = client.tokens.last!;
    expect(identical(first, second), isFalse);
    expect(second.isCancelled, isFalse);

    client.response.complete({...order.rawJson, 'notes': 'Detalle actualizado'});
    await tester.pumpAndSettle();
    expect(second.isCancelled, isFalse);
    expect(tester.takeException(), isNull);
    await close();
  });
}
