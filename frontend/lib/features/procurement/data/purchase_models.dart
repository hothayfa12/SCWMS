class ExchangeRateQuote {
  const ExchangeRateQuote({
    required this.base,
    required this.quote,
    required this.rate,
    required this.date,
    required this.source,
  });

  final String base;
  final String quote;
  final String rate;
  final String date;
  final String source;

  double get rateValue => double.tryParse(rate) ?? 0;

  factory ExchangeRateQuote.fromJson(Map<String, dynamic> json) {
    return ExchangeRateQuote(
      base: (json['base'] ?? '').toString().toUpperCase(),
      quote: (json['quote'] ?? 'USD').toString().toUpperCase(),
      rate: (json['rate'] ?? '0').toString(),
      date: (json['date'] ?? '').toString(),
      source: (json['source'] ?? 'Frankfurter').toString(),
    );
  }
}

class PurchaseOrderLine {
  const PurchaseOrderLine({
    required this.id,
    required this.productId,
    required this.productSku,
    required this.productName,
    required this.orderedQty,
    this.unitPrice,
    this.lineTotal,
    this.offerCurrency,
    this.offerUnitPrice,
    this.exchangeRate,
    this.exchangeRateAt,
    this.exchangeRateSource,
    required this.acceptedQty,
    required this.damagedQty,
    required this.remainingQty,
  });

  final String id;
  final String productId;
  final String productSku;
  final String productName;
  final String orderedQty;
  final String? unitPrice; // null for WO (financial masking)
  final String? lineTotal; // null for WO
  final String? offerCurrency; // null for WO or manual USD pricing
  final String? offerUnitPrice; // null for WO or manual USD pricing
  final String? exchangeRate; // null for WO or manual USD pricing
  final String? exchangeRateAt;
  final String? exchangeRateSource;
  final String acceptedQty;
  final String damagedQty;
  final String remainingQty;

  bool get hasExchangeRateInfo =>
      offerCurrency != null &&
      offerCurrency!.isNotEmpty &&
      exchangeRate != null &&
      exchangeRate!.isNotEmpty;

  factory PurchaseOrderLine.fromJson(Map<String, dynamic> json) {
    final prod = json['product'];
    return PurchaseOrderLine(
      id: (json['id'] ?? '').toString(),
      productId:
          prod is Map
              ? (prod['id'] ?? '').toString()
              : (json['productId'] ?? '').toString(),
      productSku:
          prod is Map ? (prod['code'] ?? prod['sku'] ?? '').toString() : '',
      productName: prod is Map ? (prod['name'] ?? '').toString() : '',
      orderedQty: (json['orderedQty'] ?? json['quantity'] ?? '0').toString(),
      unitPrice: json['unitPrice']?.toString(),
      lineTotal: json['lineTotal']?.toString(),
      offerCurrency: json['offerCurrency']?.toString(),
      offerUnitPrice: json['offerUnitPrice']?.toString(),
      exchangeRate: json['exchangeRate']?.toString(),
      exchangeRateAt: json['exchangeRateAt']?.toString(),
      exchangeRateSource: json['exchangeRateSource']?.toString(),
      acceptedQty: (json['acceptedQty'] ?? '0').toString(),
      damagedQty: (json['damagedQty'] ?? '0').toString(),
      remainingQty:
          (json['remainingQty'] ?? json['orderedQty'] ?? '0').toString(),
    );
  }
}

class PurchaseOrderTimelineEvent {
  const PurchaseOrderTimelineEvent({
    required this.action,
    required this.at,
    required this.actorName,
    this.details,
  });

  final String action;
  final String at;
  final String actorName;
  final String? details;

  factory PurchaseOrderTimelineEvent.fromJson(Map<String, dynamic> json) {
    final actor = json['actor'];
    return PurchaseOrderTimelineEvent(
      action: (json['action'] ?? '').toString(),
      at: (json['at'] ?? '').toString(),
      actorName:
          actor is Map ? (actor['name'] ?? 'System').toString() : 'System',
      details: json['details']?.toString(),
    );
  }
}

class PurchaseOrderDetail {
  const PurchaseOrderDetail({
    required this.id,
    required this.orderNumber,
    required this.supplierId,
    required this.supplierName,
    required this.warehouseId,
    required this.warehouseName,
    required this.createdByName,
    required this.orderDate,
    this.expectedArrival,
    required this.status,
    this.currency,
    this.total,
    required this.version,
    this.notes,
    this.supplierConfirmedAt,
    this.supplierReference,
    this.paymentStatus,
    this.emailSendStatus,
    this.items = const [],
    this.timeline = const [],
    this.allowedActions = const [],
  });

  final String id;
  final String orderNumber;
  final String supplierId;
  final String supplierName;
  final String warehouseId;
  final String warehouseName;
  final String createdByName;
  final String orderDate;
  final String? expectedArrival;
  final String status;
  final String? currency;
  final String? total;
  final int version;
  final String? notes;
  final String? supplierConfirmedAt;
  final String? supplierReference;
  final String? paymentStatus; // UNPAID | PARTIAL | PAID
  final String? emailSendStatus;
  final List<PurchaseOrderLine> items;
  final List<PurchaseOrderTimelineEvent> timeline;
  final List<String> allowedActions;

  bool can(String action) => allowedActions.contains(action);

  factory PurchaseOrderDetail.fromJson(Map<String, dynamic> json) {
    final sup = json['supplier'];
    final wh = json['warehouse'];
    final cb = json['createdBy'];
    final rawItems = json['items'];
    final rawTimeline = json['timeline'];
    final rawActions = json['allowedActions'];

    return PurchaseOrderDetail(
      id: (json['id'] ?? '').toString(),
      orderNumber: (json['orderNumber'] ?? '').toString(),
      supplierId: sup is Map ? (sup['id'] ?? '').toString() : '',
      supplierName: sup is Map ? (sup['name'] ?? '').toString() : '',
      warehouseId: wh is Map ? (wh['id'] ?? '').toString() : '',
      warehouseName: wh is Map ? (wh['name'] ?? '').toString() : '',
      createdByName: cb is Map ? (cb['name'] ?? '').toString() : '',
      orderDate: (json['orderDate'] ?? '').toString(),
      expectedArrival: json['expectedArrival']?.toString(),
      status: (json['status'] ?? 'DRAFT').toString(),
      currency: json['currency']?.toString(),
      total: json['total']?.toString(),
      version:
          json['version'] is int
              ? json['version'] as int
              : int.tryParse('${json['version'] ?? 0}') ?? 0,
      notes: json['notes']?.toString(),
      supplierConfirmedAt: json['supplierConfirmedAt']?.toString(),
      supplierReference: json['supplierReference']?.toString(),
      paymentStatus: json['paymentStatus']?.toString(),
      emailSendStatus: json['emailSendStatus']?.toString(),
      items:
          rawItems is List
              ? rawItems
                  .whereType<Map>()
                  .map(
                    (e) => PurchaseOrderLine.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList()
              : const [],
      timeline:
          rawTimeline is List
              ? rawTimeline
                  .whereType<Map>()
                  .map(
                    (e) => PurchaseOrderTimelineEvent.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList()
              : const [],
      allowedActions:
          rawActions is List
              ? rawActions.map((e) => e.toString()).toList()
              : const [],
    );
  }
}

class PurchaseReceiptSummary {
  const PurchaseReceiptSummary({
    required this.id,
    required this.receivedAt,
    required this.receivedByName,
    required this.acceptedTotal,
    required this.damagedTotal,
  });

  final String id;
  final String receivedAt;
  final String receivedByName;
  final String acceptedTotal;
  final String damagedTotal;

  factory PurchaseReceiptSummary.fromJson(Map<String, dynamic> json) {
    final rb = json['receivedBy'];
    return PurchaseReceiptSummary(
      id: (json['id'] ?? '').toString(),
      receivedAt: (json['receivedAt'] ?? '').toString(),
      receivedByName: rb is Map ? (rb['name'] ?? '').toString() : '',
      acceptedTotal: (json['acceptedTotal'] ?? '0').toString(),
      damagedTotal: (json['damagedTotal'] ?? '0').toString(),
    );
  }
}

class CreatePurchaseLineInput {
  const CreatePurchaseLineInput({
    required this.productId,
    required this.quantity,
    this.unitPrice,
    this.supplierProductId,
  });

  final String productId;
  final String quantity;
  final String? unitPrice;
  final String? supplierProductId;

  Map<String, dynamic> toJson() {
    final hasOffer =
        supplierProductId != null && supplierProductId!.trim().isNotEmpty;
    return {
      'productId': productId,
      'quantity': quantity.trim(),
      if (hasOffer)
        'supplierProductId': supplierProductId!.trim()
      else if (unitPrice != null && unitPrice!.trim().isNotEmpty)
        'unitPrice': unitPrice!.trim(),
    };
  }
}

class ReceiptLineInput {
  const ReceiptLineInput({
    required this.purchaseOrderItemId,
    required this.acceptedQty,
    required this.damagedQty,
    this.inspectionNotes,
  });

  final String purchaseOrderItemId;
  final String acceptedQty;
  final String damagedQty;
  final String? inspectionNotes;

  Map<String, dynamic> toJson() => {
    'purchaseOrderItemId': purchaseOrderItemId,
    'acceptedQty': acceptedQty.trim(),
    'damagedQty': damagedQty.trim(),
    if (inspectionNotes != null && inspectionNotes!.trim().isNotEmpty)
      'inspectionNotes': inspectionNotes!.trim(),
  };
}

class PurchaseCorrespondenceItem {
  const PurchaseCorrespondenceItem({
    required this.id,
    required this.recipient,
    required this.subject,
    required this.status,
    required this.createdAt,
    this.sentAt,
    this.messageId,
    this.content,
  });

  final String id;
  final String recipient;
  final String subject;
  final String status;
  final String createdAt;
  final String? sentAt;
  final String? messageId;
  final String? content;

  factory PurchaseCorrespondenceItem.fromJson(Map<String, dynamic> json) {
    return PurchaseCorrespondenceItem(
      id: (json['id'] ?? '').toString(),
      recipient: (json['recipient'] ?? '').toString(),
      subject: (json['subject'] ?? '').toString(),
      status: (json['status'] ?? 'PENDING').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      sentAt: json['sentAt']?.toString(),
      messageId: json['messageId']?.toString(),
      content: json['content']?.toString(),
    );
  }
}
