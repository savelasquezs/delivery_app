import '../../../core/constants/delivery_payroll.dart';

enum OrderStatus {
  taken,
  inPreparation,
  ready,
  onTheWay,
  delivered,
  cancelled;

  String get displayName => switch (this) {
        OrderStatus.taken => 'Tomado',
        OrderStatus.inPreparation => 'En preparación',
        OrderStatus.ready => 'Listo',
        OrderStatus.onTheWay => 'En camino',
        OrderStatus.delivered => 'Entregado',
        OrderStatus.cancelled => 'Cancelado',
      };

  String get apiValue => switch (this) {
        OrderStatus.taken => 'taken',
        OrderStatus.inPreparation => 'inPreparation',
        OrderStatus.ready => 'ready',
        OrderStatus.onTheWay => 'onTheWay',
        OrderStatus.delivered => 'delivered',
        OrderStatus.cancelled => 'cancelled',
      };

  static OrderStatus fromApi(String value) {
    return switch (value.toLowerCase()) {
      'taken' => OrderStatus.taken,
      'inpreparation' || 'in_preparation' => OrderStatus.inPreparation,
      'ready' => OrderStatus.ready,
      'ontheway' || 'on_the_way' => OrderStatus.onTheWay,
      'delivered' => OrderStatus.delivered,
      'cancelled' => OrderStatus.cancelled,
      _ => OrderStatus.taken,
    };
  }
}

class OrderAddress {
  final int? id;
  final String? street;
  final String? neighborhood;
  final String? city;
  final String? notes;

  const OrderAddress({
    this.id,
    this.street,
    this.neighborhood,
    this.city,
    this.notes,
  });

  factory OrderAddress.fromJson(Map<String, dynamic> json) => OrderAddress(
        id: json['id'] as int?,
        street: json['street'] as String? ?? json['address'] as String?,
        neighborhood: json['neighborhood'] as String?,
        city: json['city'] as String?,
        notes: json['notes'] as String? ?? json['additionalInfo'] as String?,
      );

  String get fullAddress {
    final parts = [street, neighborhood, city]
        .whereType<String>()
        .where((p) => p.isNotEmpty)
        .toList();
    return parts.join(', ');
  }
}

class OrderCustomer {
  final int id;
  final String name;
  final String? phone;
  final String? whatsAppUsername;

  const OrderCustomer({
    required this.id,
    required this.name,
    this.phone,
    this.whatsAppUsername,
  });

  factory OrderCustomer.fromJson(Map<String, dynamic> json) => OrderCustomer(
        id: json['id'] as int? ?? 0,
        name: json['name'] as String? ?? '',
        phone: json['phone'] as String?,
        whatsAppUsername: json['whatsAppUsername'] as String? ??
            json['whatsappUsername'] as String?,
      );
}

class OrderItem {
  final int id;
  final String productName;
  final int quantity;
  final double unitPrice;
  final double subtotal;
  final String? notes;

  const OrderItem({
    required this.id,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.subtotal,
    this.notes,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
        id: json['id'] as int,
        productName: json['productName'] as String? ?? '',
        quantity: json['quantity'] as int,
        unitPrice: (json['unitPrice'] as num).toDouble(),
        subtotal: (json['subtotal'] as num?)?.toDouble() ??
            ((json['quantity'] as int) * (json['unitPrice'] as num).toDouble()),
        notes: json['notes'] as String?,
      );
}

class OrderLineSummary {
  final String productName;
  final int quantity;
  final String? categoryName;

  const OrderLineSummary({
    required this.productName,
    required this.quantity,
    this.categoryName,
  });

  factory OrderLineSummary.fromJson(Map<String, dynamic> json) =>
      OrderLineSummary(
        productName: json['productName'] as String? ?? '',
        quantity: json['quantity'] as int? ?? 0,
        categoryName: json['categoryName'] as String?,
      );
}

class Order {
  final Map<String, dynamic> rawJson;
  int get managementVersion => (rawJson['managementVersion'] as num?)?.toInt() ?? 0;
  String? get addressVersion => rawJson['addressVersion'] as String?;
  /// Tolerancia COP al comparar total vs pagos (decimales / redondeo).
  static const double kPaymentCoverTolerance = 0.5;

  final int id;
  final OrderStatus status;
  final String type;
  final DateTime createdAt;
  final double total;
  final double? deliveryFee;
  final String? notes;
  final OrderCustomer? customer;
  final OrderAddress? address;
  final List<OrderItem> items;
  final int branchId;
  final String? branchName;
  final int? deliveryManId;
  final String? deliveryManName;
  final int? deliveryRouteId;
  final int? deliveryRouteStopSequence;

  /// Campos planos del API (OrderDto), alineados con el front web.
  final int? customerId;
  final int? addressId;
  final String? addressDescription;
  final String? addressAdditionalInfo;
  final int? neighborhoodId;
  final String? neighborhoodName;
  final double? latitude;
  final double? longitude;
  final String? deliveryRoutePlanningWarnings;
  final List<OrderLineSummary> summaryLines;

  /// Efectivo ya cobrado en sucursal (API).
  final bool paidInStoreCash;

  /// Monto registrado como cobrado en tienda (API); null = asumir pago completo.
  final double? paidInStoreCashAmount;

  /// Suma pagos banco+app cuando el JSON los trae; si no, 0.
  final double nonCashPaymentsTotal;
  final double unrepresentedDepositsTotal;

  /// Inicio preparación / reserva (OrderDto).
  final DateTime? prepareAt;
  final DateTime? reservedFor;

  /// Tiempos por estado; claves en minúsculas (`taken`, `inpreparation`, …).
  final Map<String, DateTime> statusTimes;

  const Order({
    this.rawJson = const {},
    required this.id,
    required this.status,
    required this.type,
    required this.createdAt,
    required this.total,
    this.deliveryFee,
    this.notes,
    this.customer,
    this.address,
    required this.items,
    required this.branchId,
    this.branchName,
    this.deliveryManId,
    this.deliveryManName,
    this.deliveryRouteId,
    this.deliveryRouteStopSequence,
    this.customerId,
    this.addressId,
    this.addressDescription,
    this.addressAdditionalInfo,
    this.neighborhoodId,
    this.neighborhoodName,
    this.latitude,
    this.longitude,
    this.deliveryRoutePlanningWarnings,
    this.summaryLines = const [],
    this.paidInStoreCash = false,
    this.paidInStoreCashAmount,
    this.nonCashPaymentsTotal = 0,
    this.unrepresentedDepositsTotal = 0,
    this.prepareAt,
    this.reservedFor,
    this.statusTimes = const {},
  });

  /// Efectivo a cobrar en entrega (alineado con backend / web).
  double get cashToCollectOnDelivery {
    final storeCash = paidInStoreCash ? paidInStoreCashAmount ?? total : 0.0;
    final remainder =
        total - nonCashPaymentsTotal - storeCash - unrepresentedDepositsTotal;
    return remainder > 0 ? remainder.roundToDouble() : 0;
  }

  bool get showYaPagoMessage =>
      total > kPaymentCoverTolerance && cashToCollectOnDelivery == 0;

  static Iterable<Map<String, dynamic>> _paymentRows(Object? value) =>
      (value as List? ?? const []).whereType<Map<String, dynamic>>();

  static double _sumPaymentAmounts(Iterable<Map<String, dynamic>> rows) =>
      rows.fold(
        0.0,
        (sum, row) => sum + (_toDouble(row['amount'] ?? row['Amount']) ?? 0),
      );

  /// Línea principal de dirección para UI (flat o anidada).
  String? get displayAddressLine {
    final d = addressDescription?.trim();
    if (d != null && d.isNotEmpty) return d;
    final a = address?.fullAddress.trim();
    if (a != null && a.isNotEmpty) return a;
    return null;
  }

  /// Barrio para UI (API plano o dirección anidada).
  String? get displayNeighborhoodLabel {
    final n = neighborhoodName?.trim();
    if (n != null && n.isNotEmpty) return n;
    final a = address?.neighborhood?.trim();
    if (a != null && a.isNotEmpty) return a;
    return null;
  }

  static double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return null;
  }

  static DateTime? _parseDate(dynamic v) {
    if (v == null) return null;
    if (v is String) return DateTime.tryParse(v);
    return null;
  }

  static Map<String, DateTime> _statusTimesFromJson(dynamic raw) {
    if (raw == null || raw is! Map) return {};
    final map = Map<dynamic, dynamic>.from(raw);
    final out = <String, DateTime>{};
    map.forEach((k, v) {
      final key = k?.toString();
      if (key == null || key.isEmpty) return;
      if (v is String) {
        final d = DateTime.tryParse(v);
        if (d != null) out[key] = d;
      }
    });
    return out;
  }

  factory Order.fromJson(Map<String, dynamic> json) {
    final nestedCustomer = json['customer'] != null
        ? OrderCustomer.fromJson(json['customer'] as Map<String, dynamic>)
        : null;
    final flatCustomerId = json['customerId'] as int?;
    final flatName = json['customerName'] as String?;
    final flatPhone = json['customerPhone'] as String?;
    final flatUsername = json['customerWhatsAppUsername'] as String? ??
        json['customerWhatsappUsername'] as String?;
    final customer = nestedCustomer != null
        ? OrderCustomer(
            id: nestedCustomer.id,
            name: nestedCustomer.name,
            phone: nestedCustomer.phone ?? flatPhone,
            whatsAppUsername: nestedCustomer.whatsAppUsername ?? flatUsername,
          )
        : ((flatCustomerId != null && flatCustomerId > 0) ||
                (flatName != null && flatName.isNotEmpty) ||
                (flatPhone != null && flatPhone.isNotEmpty) ||
                (flatUsername != null && flatUsername.isNotEmpty)
            ? OrderCustomer(
                id: flatCustomerId ?? 0,
                name: flatName ?? '',
                phone: flatPhone,
                whatsAppUsername: flatUsername,
              )
            : null);

    final flatAddrDesc = json['addressDescription'] as String? ??
        json['AddressDescription'] as String?;
    final flatAddrInfo = json['addressAdditionalInfo'] as String? ??
        json['AddressAdditionalInfo'] as String?;
    final flatNeighborhoodName = json['neighborhoodName'] as String? ??
        json['NeighborhoodName'] as String?;
    final flatAddressId = json['addressId'] as int?;

    final nestedAddress = json['address'] != null
        ? OrderAddress.fromJson(json['address'] as Map<String, dynamic>)
        : null;

    final address = nestedAddress ??
        ((flatAddrDesc != null && flatAddrDesc.isNotEmpty) ||
                flatAddressId != null
            ? OrderAddress(
                id: flatAddressId,
                street: flatAddrDesc,
                neighborhood: flatNeighborhoodName,
                city: null,
                notes: flatAddrInfo,
              )
            : null);

    final details = json['orderDetails'] as List<dynamic>? ?? [];
    final bankPayments = _paymentRows(json['bankPayments']);
    final appPayments = _paymentRows(json['appPayments']);
    final deposits = _paymentRows(json['reservationDeposits']);
    final unrepresentedDeposits = deposits.where((deposit) {
      if (deposit['isEffective'] == true) {
        return deposit['cashAppliedToOrder'] != true;
      }
      final payments = deposit['appId'] != null ? appPayments : bankPayments;
      final id = deposit['id'];
      return id == null ||
          !payments.any((payment) => payment['sourceReservationDepositId'] == id);
    });

    return Order(
      rawJson: Map<String, dynamic>.unmodifiable(json),
      id: json['id'] as int,
      status: OrderStatus.fromApi(json['status'] as String? ?? 'taken'),
      type: json['type'] as String? ?? 'delivery',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      total: (json['total'] as num?)?.toDouble() ?? 0,
      deliveryFee: (json['deliveryFee'] as num?)?.toDouble(),
      notes: json['notes'] as String?,
      customer: customer,
      address: address,
      items: details
          .map((e) => OrderItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      branchId: json['branchId'] as int? ?? json['BranchId'] as int? ?? 0,
      branchName:
          json['branchName'] as String? ?? json['BranchName'] as String?,
      deliveryManId: json['deliveryManId'] as int?,
      deliveryManName: json['deliveryManName'] as String?,
      deliveryRouteId: json['deliveryRouteId'] as int?,
      deliveryRouteStopSequence: json['deliveryRouteStopSequence'] as int?,
      customerId: flatCustomerId ?? nestedCustomer?.id,
      addressId: flatAddressId ?? nestedAddress?.id,
      addressDescription: flatAddrDesc,
      addressAdditionalInfo: flatAddrInfo,
      neighborhoodId:
          json['neighborhoodId'] as int? ?? json['NeighborhoodId'] as int?,
      neighborhoodName: flatNeighborhoodName,
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      deliveryRoutePlanningWarnings:
          json['deliveryRoutePlanningWarnings'] as String?,
      summaryLines: (json['summaryLines'] as List<dynamic>? ?? [])
          .map((e) => OrderLineSummary.fromJson(e as Map<String, dynamic>))
          .toList(),
      paidInStoreCash: json['paidInStoreCash'] as bool? ?? false,
      paidInStoreCashAmount: _toDouble(json['paidInStoreCashAmount']),
      nonCashPaymentsTotal:
          _sumPaymentAmounts(
                  bankPayments.where((p) => p['isAppSettlement'] != true)) +
              _sumPaymentAmounts(
                  appPayments.where((p) => p['isReversed'] != true)),
      unrepresentedDepositsTotal: _sumPaymentAmounts(unrepresentedDeposits),
      prepareAt: _parseDate(json['prepareAt'] ?? json['PrepareAt']),
      reservedFor: _parseDate(json['reservedFor'] ?? json['ReservedFor']),
      statusTimes:
          _statusTimesFromJson(json['statusTimes'] ?? json['StatusTimes']),
    );
  }

  Order copyWithAddressFields({
    String? addressDescription,
    String? addressAdditionalInfo,
    double? latitude,
    double? longitude,
    int? neighborhoodId,
    String? neighborhoodName,
  }) {
    final nextDesc =
        addressDescription ?? this.addressDescription ?? address?.street;
    final nextInfo = addressAdditionalInfo ?? this.addressAdditionalInfo;
    final nextNeighborhoodName = neighborhoodName ?? this.neighborhoodName;
    final nextNeighborhoodId = neighborhoodId ?? this.neighborhoodId;
    final nextLat = latitude ?? this.latitude;
    final nextLng = longitude ?? this.longitude;

    OrderAddress? nextAddress;
    if ((nextDesc != null && nextDesc.isNotEmpty) || address != null) {
      nextAddress = OrderAddress(
        id: addressId ?? address?.id,
        street: (nextDesc != null && nextDesc.isNotEmpty)
            ? nextDesc
            : address?.street,
        neighborhood: nextNeighborhoodName ?? address?.neighborhood,
        city: address?.city,
        notes: nextInfo ?? address?.notes,
      );
    }

    return Order(
      rawJson: {...rawJson, 'addressDescription': nextDesc, 'addressAdditionalInfo': nextInfo,
        'latitude': nextLat, 'longitude': nextLng, 'neighborhoodId': nextNeighborhoodId,
        'neighborhoodName': nextNeighborhoodName},
      id: id,
      status: status,
      type: type,
      createdAt: createdAt,
      total: total,
      deliveryFee: deliveryFee,
      notes: notes,
      customer: customer,
      address: nextAddress,
      items: items,
      branchId: branchId,
      branchName: branchName,
      deliveryManId: deliveryManId,
      deliveryManName: deliveryManName,
      deliveryRouteId: deliveryRouteId,
      deliveryRouteStopSequence: deliveryRouteStopSequence,
      customerId: customerId,
      addressId: addressId,
      addressDescription: nextDesc,
      addressAdditionalInfo: nextInfo,
      neighborhoodId: nextNeighborhoodId,
      neighborhoodName: nextNeighborhoodName,
      latitude: nextLat,
      longitude: nextLng,
      deliveryRoutePlanningWarnings: deliveryRoutePlanningWarnings,
      summaryLines: summaryLines,
      paidInStoreCash: paidInStoreCash,
      paidInStoreCashAmount: paidInStoreCashAmount,
      nonCashPaymentsTotal: nonCashPaymentsTotal,
      unrepresentedDepositsTotal: unrepresentedDepositsTotal,
      prepareAt: prepareAt,
      reservedFor: reservedFor,
      statusTimes: statusTimes,
    );
  }
}

class PagedOrders {
  final List<Order> items;
  final int totalCount;
  final int page;
  final int pageSize;

  const PagedOrders({
    required this.items,
    required this.totalCount,
    required this.page,
    required this.pageSize,
  });

  bool get hasMore => (page * pageSize) < totalCount;

  factory PagedOrders.fromJson(Map<String, dynamic> json) => PagedOrders(
        items: (json['items'] as List<dynamic>? ?? [])
            .map((e) => Order.fromJson(e as Map<String, dynamic>))
            .toList(),
        totalCount: json['totalCount'] as int? ?? 0,
        page: json['page'] as int? ?? 1,
        pageSize: json['pageSize'] as int? ?? 10,
      );

  factory PagedOrders.empty() =>
      const PagedOrders(items: [], totalCount: 0, page: 1, pageSize: 10);
}

class BranchSummary {
  final int branchId;
  final String branchName;
  final int deliveredCount;

  /// Suma de fees de envío de los pedidos (100 %).
  final double totalDeliveryFee;

  /// Parte del domiciliario según política de nómina del servidor.
  final double payableDeliveryFee;

  const BranchSummary({
    required this.branchId,
    required this.branchName,
    required this.deliveredCount,
    required this.totalDeliveryFee,
    required this.payableDeliveryFee,
  });

  factory BranchSummary.fromJson(Map<String, dynamic> json) {
    final delivered = (json['deliveredCount'] as num?)?.toInt() ??
        (json['orderCount'] as num?)?.toInt() ??
        0;
    final totalFee = (json['totalDeliveryFee'] as num?)?.toDouble() ?? 0.0;
    final payableExplicit = json['payableDeliveryFee'] as num?;
    final double payableDeliveryFee;
    if (payableExplicit != null) {
      payableDeliveryFee = payableExplicit.toDouble();
    } else if (totalFee > 0) {
      payableDeliveryFee = totalFee * kDeliveryFeeDriverShare;
    } else {
      payableDeliveryFee = ((json['totalAmount'] as num?)?.toDouble() ?? 0) *
          kDeliveryFeeDriverShare;
    }
    return BranchSummary(
      branchId: json['branchId'] as int? ?? 0,
      branchName: json['branchName'] as String? ?? '',
      deliveredCount: delivered,
      totalDeliveryFee: totalFee,
      payableDeliveryFee: payableDeliveryFee,
    );
  }
}
