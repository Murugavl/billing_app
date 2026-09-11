// Riverpod providers for Reports & Analytics — Sales vs Purchases, Suppliers, CSV Export
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/app_database.dart';
import '../providers/items_provider.dart';
import '../providers/suppliers_provider.dart';
import '../services/database_provider.dart';

/// Date range filter enum for reports
enum ReportDateFilter { today, thisWeek, thisMonth, custom }

class DateRange {
  final DateTime start;
  final DateTime end;

  const DateRange(this.start, this.end);
}

class CustomerRevenue {
  final int customerId;
  final String customerName;
  final String? customerPhone;
  final double totalRevenue;
  final int invoiceCount;

  const CustomerRevenue({
    required this.customerId,
    required this.customerName,
    this.customerPhone,
    required this.totalRevenue,
    required this.invoiceCount,
  });
}

class SalesReportData {
  final double totalSales;
  final int invoiceCount;
  final double averageInvoiceValue;
  final List<Document> invoices;

  const SalesReportData({
    required this.totalSales,
    required this.invoiceCount,
    required this.averageInvoiceValue,
    required this.invoices,
  });
}

class PurchaseReportData {
  final double totalPurchases;
  final int billCount;
  final double averageBillValue;
  final List<PurchaseBill> bills;

  const PurchaseReportData({
    required this.totalPurchases,
    required this.billCount,
    required this.averageBillValue,
    required this.bills,
  });
}

class OutstandingCustomerReport {
  final int customerId;
  final String customerName;
  final String? customerPhone;
  final double totalOutstanding;
  final int unpaidInvoicesCount;

  const OutstandingCustomerReport({
    required this.customerId,
    required this.customerName,
    this.customerPhone,
    required this.totalOutstanding,
    required this.unpaidInvoicesCount,
  });
}

/// Provider for active date filter
class ReportDateFilterNotifier extends Notifier<ReportDateFilter> {
  @override
  ReportDateFilter build() => ReportDateFilter.thisMonth;

  void setFilter(ReportDateFilter filter) => state = filter;
}

final reportDateFilterProvider =
    NotifierProvider<ReportDateFilterNotifier, ReportDateFilter>(
  ReportDateFilterNotifier.new,
);

class ReportCustomDateRangeNotifier extends Notifier<DateRange?> {
  @override
  DateRange? build() => null;

  void setRange(DateRange? range) => state = range;
}

final reportCustomDateRangeProvider =
    NotifierProvider<ReportCustomDateRangeNotifier, DateRange?>(
  ReportCustomDateRangeNotifier.new,
);

/// Calculates active DateRange from filter
final activeDateRangeProvider = Provider<DateRange>((ref) {
  final filter = ref.watch(reportDateFilterProvider);
  final customRange = ref.watch(reportCustomDateRangeProvider);
  final now = DateTime.now();

  switch (filter) {
    case ReportDateFilter.today:
      final start = DateTime(now.year, now.month, now.day);
      final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
      return DateRange(start, end);
    case ReportDateFilter.thisWeek:
      final weekday = now.weekday;
      final start = DateTime(now.year, now.month, now.day).subtract(Duration(days: weekday - 1));
      final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
      return DateRange(start, end);
    case ReportDateFilter.thisMonth:
      final start = DateTime(now.year, now.month, 1);
      final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
      return DateRange(start, end);
    case ReportDateFilter.custom:
      if (customRange != null) return customRange;
      final start = DateTime(now.year, now.month, 1);
      final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
      return DateRange(start, end);
  }
});

/// Sales Report Provider
final salesReportProvider = StreamProvider<SalesReportData>((ref) {
  final docsDao = ref.watch(documentsDaoProvider);
  final range = ref.watch(activeDateRangeProvider);

  return docsDao.watchDocumentsByType('invoice').map((invoices) {
    final filtered = invoices.where((doc) {
      return doc.date.isAfter(range.start.subtract(const Duration(seconds: 1))) &&
          doc.date.isBefore(range.end.add(const Duration(seconds: 1)));
    }).toList();

    double totalSales = 0.0;
    for (final doc in filtered) {
      totalSales += doc.grandTotal;
    }

    final count = filtered.length;
    final avg = count > 0 ? totalSales / count : 0.0;

    return SalesReportData(
      totalSales: double.parse(totalSales.toStringAsFixed(2)),
      invoiceCount: count,
      averageInvoiceValue: double.parse(avg.toStringAsFixed(2)),
      invoices: filtered,
    );
  });
});

/// Purchase Report Provider
final purchaseReportProvider = StreamProvider<PurchaseReportData>((ref) {
  final purchasesDao = ref.watch(purchaseBillsDaoProvider);
  final range = ref.watch(activeDateRangeProvider);

  return purchasesDao.watchAllPurchaseBills().map((bills) {
    final filtered = bills.where((b) {
      return b.date.isAfter(range.start.subtract(const Duration(seconds: 1))) &&
          b.date.isBefore(range.end.add(const Duration(seconds: 1)));
    }).toList();

    double totalPurchases = 0.0;
    for (final bill in filtered) {
      totalPurchases += bill.grandTotal;
    }

    final count = filtered.length;
    final avg = count > 0 ? totalPurchases / count : 0.0;

    return PurchaseReportData(
      totalPurchases: double.parse(totalPurchases.toStringAsFixed(2)),
      billCount: count,
      averageBillValue: double.parse(avg.toStringAsFixed(2)),
      bills: filtered,
    );
  });
});

/// Top Customers by Revenue Provider
final topCustomersProvider = StreamProvider<List<CustomerRevenue>>((ref) {
  final docsDao = ref.watch(documentsDaoProvider);

  return docsDao.watchDocumentsByType('invoice').map((invoices) {
    final Map<int, CustomerRevenue> map = {};
    for (final doc in invoices) {
      if (doc.customerId == null) continue;
      final id = doc.customerId!;
      final existing = map[id];

      if (existing == null) {
        map[id] = CustomerRevenue(
          customerId: id,
          customerName: doc.customerName,
          customerPhone: doc.customerPhone,
          totalRevenue: doc.grandTotal,
          invoiceCount: 1,
        );
      } else {
        map[id] = CustomerRevenue(
          customerId: id,
          customerName: doc.customerName,
          customerPhone: doc.customerPhone,
          totalRevenue: double.parse((existing.totalRevenue + doc.grandTotal).toStringAsFixed(2)),
          invoiceCount: existing.invoiceCount + 1,
        );
      }
    }

    final list = map.values.toList();
    list.sort((a, b) => b.totalRevenue.compareTo(a.totalRevenue));
    return list;
  });
});

/// Outstanding Payments Report Provider (sorted highest balance due first)
final outstandingReportProvider = StreamProvider<List<OutstandingCustomerReport>>((ref) {
  final docsDao = ref.watch(documentsDaoProvider);

  return docsDao.watchDocumentsByType('invoice').map((invoices) {
    final Map<int, OutstandingCustomerReport> map = {};
    for (final doc in invoices) {
      if (doc.status == 'paid' || doc.customerId == null) continue;
      final due = doc.balanceDue ?? 0.0;
      if (due <= 0) continue;

      final id = doc.customerId!;
      final existing = map[id];

      if (existing == null) {
        map[id] = OutstandingCustomerReport(
          customerId: id,
          customerName: doc.customerName,
          customerPhone: doc.customerPhone,
          totalOutstanding: due,
          unpaidInvoicesCount: 1,
        );
      } else {
        map[id] = OutstandingCustomerReport(
          customerId: id,
          customerName: doc.customerName,
          customerPhone: doc.customerPhone,
          totalOutstanding: double.parse((existing.totalOutstanding + due).toStringAsFixed(2)),
          unpaidInvoicesCount: existing.unpaidInvoicesCount + 1,
        );
      }
    }

    final list = map.values.toList();
    list.sort((a, b) => b.totalOutstanding.compareTo(a.totalOutstanding));
    return list;
  });
});

// ══════════════════════════════════════════════════════════════════════════════
// Phase 34 — Vendor Performance & Item Margin Data
// ══════════════════════════════════════════════════════════════════════════════

/// Per-vendor aggregation of sales value, purchase cost, and margin.
/// Internal-only — never surfaced on PDFs.
class VendorPerformance {
  final int? vendorId;
  final String vendorName;
  final double totalSalesValue;
  final double totalCostValue;
  final double margin;
  final double marginPercent;
  final int lineItemCount;

  const VendorPerformance({
    required this.vendorId,
    required this.vendorName,
    required this.totalSalesValue,
    required this.totalCostValue,
    required this.margin,
    required this.marginPercent,
    required this.lineItemCount,
  });
}

/// Per-item margin snapshot for the Item Margin Overview.
class ItemMarginData {
  final int itemId;
  final String itemName;
  final double sellingPrice;
  final double? purchaseCost;
  final String? vendorName;
  final double? markupPercent;
  final double? marginPercent;

  const ItemMarginData({
    required this.itemId,
    required this.itemName,
    required this.sellingPrice,
    this.purchaseCost,
    this.vendorName,
    this.markupPercent,
    this.marginPercent,
  });
}

/// Vendor Performance report, scoped to the active date range.
/// Groups invoice line items by vendorId, computes margin using item.lastPurchasePrice.
/// Internal-only — never on PDF.
final vendorPerformanceProvider =
    FutureProvider.autoDispose<List<VendorPerformance>>((ref) async {
  final range = ref.watch(activeDateRangeProvider);
  final docsDao = ref.watch(documentsDaoProvider);
  final allItems = await ref.watch(itemsStreamProvider.future);
  final allSuppliers = await ref.watch(suppliersStreamProvider.future);

  final lineItems = await docsDao.getInvoiceLineItemsInRange(range.start, range.end);

  // Build fast lookup maps
  final itemMap = {for (final i in allItems) i.id: i};
  final supplierMap = {for (final s in allSuppliers) s.id: s.name};

  // Group line items by vendorId (null = "No Vendor" bucket)
  final Map<int?, _VendorBucket> buckets = {};

  for (final line in lineItems) {
    final key = line.vendorId; // null → "No Vendor"
    final bucket = buckets.putIfAbsent(
      key,
      () => _VendorBucket(
        vendorId: key,
        vendorName: key != null
            ? (supplierMap[key] ?? line.vendorName ?? 'Unknown Vendor')
            : '— No Vendor —',
      ),
    );

    bucket.totalSalesValue += line.lineTotal;
    bucket.lineItemCount++;

    // Cost = lastPurchasePrice × quantity (best-known approximation)
    if (line.itemId != null) {
      final item = itemMap[line.itemId!];
      if (item != null && item.lastPurchasePrice != null) {
        bucket.totalCostValue += item.lastPurchasePrice! * line.quantity;
      }
    }
  }

  final result = buckets.values.map((b) {
    final margin = double.parse(
        (b.totalSalesValue - b.totalCostValue).toStringAsFixed(2));
    final marginPct = b.totalSalesValue > 0
        ? double.parse(
            ((margin / b.totalSalesValue) * 100).toStringAsFixed(1))
        : 0.0;
    return VendorPerformance(
      vendorId: b.vendorId,
      vendorName: b.vendorName,
      totalSalesValue: double.parse(b.totalSalesValue.toStringAsFixed(2)),
      totalCostValue: double.parse(b.totalCostValue.toStringAsFixed(2)),
      margin: margin,
      marginPercent: marginPct,
      lineItemCount: b.lineItemCount,
    );
  }).toList();

  // Sort: best margin % first; "No Vendor" bucket (vendorId == null) always last
  result.sort((a, b) {
    if (a.vendorId == null && b.vendorId != null) return 1;
    if (a.vendorId != null && b.vendorId == null) return -1;
    return b.marginPercent.compareTo(a.marginPercent);
  });

  return result;
});

/// Per-item margin snapshot for the Item Margin Overview section.
final itemMarginDataProvider =
    FutureProvider.autoDispose<List<ItemMarginData>>((ref) async {
  final allItems = await ref.watch(itemsStreamProvider.future);
  final allSuppliers = await ref.watch(suppliersStreamProvider.future);
  final supplierMap = {for (final s in allSuppliers) s.id: s.name};

  final result = allItems.map((item) {
    final cost = item.lastPurchasePrice;
    final selling = item.defaultPrice;
    final vendorName = item.preferredVendorId != null
        ? supplierMap[item.preferredVendorId!]
        : null;

    double? markup;
    double? margin;
    if (cost != null && cost > 0) {
      markup = double.parse(((selling - cost) / cost * 100).toStringAsFixed(1));
      margin = double.parse(((selling - cost) / selling * 100).toStringAsFixed(1));
    }

    return ItemMarginData(
      itemId: item.id,
      itemName: item.name,
      sellingPrice: selling,
      purchaseCost: cost,
      vendorName: vendorName,
      markupPercent: markup,
      marginPercent: margin,
    );
  }).toList();

  // Sort by markup % descending; items with no cost go to bottom
  result.sort((a, b) {
    if (a.markupPercent == null && b.markupPercent == null) return 0;
    if (a.markupPercent == null) return 1;
    if (b.markupPercent == null) return -1;
    return b.markupPercent!.compareTo(a.markupPercent!);
  });

  return result;
});

/// Internal bucket used during Vendor Performance aggregation.
class _VendorBucket {
  final int? vendorId;
  final String vendorName;
  double totalSalesValue = 0.0;
  double totalCostValue = 0.0;
  int lineItemCount = 0;

  _VendorBucket({required this.vendorId, required this.vendorName});
}
