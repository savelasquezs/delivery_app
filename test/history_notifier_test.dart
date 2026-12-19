import 'dart:async';

import 'package:delivery_app/features/history/presentation/history_notifier.dart';
import 'package:delivery_app/features/orders/data/order_repository.dart';
import 'package:delivery_app/features/orders/models/order_models.dart';
import 'package:flutter_test/flutter_test.dart';

class _HistoryRepository extends Fake implements OrderRepository {
  final pages = <Completer<PagedOrders>>[];
  final requestedPages = <int>[];
  final summaryDates = <String?>[];

  @override
  Future<PagedOrders> getAssignedOrders({
    required int deliverymanId,
    int page = 1,
    int pageSize = 20,
    String? fromDate,
    String? toDate,
    int? branchId,
    String? status,
    String? type,
    bool includeOnsiteActiveInHistory = false,
    int? neighborhoodId,
  }) {
    requestedPages.add(page);
    final pending = Completer<PagedOrders>();
    pages.add(pending);
    return pending.future;
  }

  @override
  Future<List<BranchSummary>> getAssignedBranchSummary({
    required int deliverymanId,
    required String fromDate,
    required String toDate,
    String? status,
    bool includeOnsiteActiveInHistory = false,
  }) async {
    summaryDates.add(fromDate);
    return [];
  }
}

const _page = PagedOrders(
  items: [],
  totalCount: 40,
  page: 1,
  pageSize: 20,
);

void main() {
  test('superseded range does not request its branch summary', () async {
    final repo = _HistoryRepository();
    final notifier = HistoryNotifier(repo, 1);
    addTearDown(notifier.dispose);

    final old = notifier.load(fromDate: '2026-12-17', toDate: '2026-12-17');
    final latest = notifier.load(fromDate: '2026-12-18', toDate: '2026-12-18');
    repo.pages[0].complete(_page);
    await old;
    repo.pages[1].complete(_page);
    await latest;

    expect(repo.summaryDates, ['2026-12-18']);
    expect(notifier.state.fromDate, '2026-12-18');
    expect(notifier.state.isLoading, isFalse);
  });

  test('scroll cannot request another page during a first-page reload',
      () async {
    final repo = _HistoryRepository();
    final notifier = HistoryNotifier(repo, 1);
    addTearDown(notifier.dispose);

    final initial = notifier.load();
    repo.pages[0].complete(_page);
    await initial;

    final reload = notifier.load();
    final overlap = notifier.loadMore();
    // Complete any unexpected request so the pre-fix test fails, not hangs.
    if (repo.pages.length > 2) {
      repo.pages[2].complete(_page);
    }
    await overlap;
    expect(repo.requestedPages, [1, 1]);
    repo.pages[1].complete(_page);
    await reload;

    final more = notifier.loadMore();
    expect(repo.requestedPages, [1, 1, 2]);
    repo.pages[2].complete(_page);
    await more;
    expect(notifier.state.currentPage, 2);
    expect(notifier.state.isLoadingMore, isFalse);
  });
}
