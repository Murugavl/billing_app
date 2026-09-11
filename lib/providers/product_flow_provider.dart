// Product Flow Providers — Vendor → Item → Customer Traceability
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/app_database.dart';
import '../services/database_provider.dart';

/// Data class representing a sold line item with vendor, customer, pricing, and margin.
class ProductFlowEntry {
  final int lineItemId;
  final int documentId;
  final String documentNumber;
  final DateTime date;
  final int? itemId;
  final String itemName;
  final String? hsnSacCode;
  final int? vendorId;
  final String vendorName;
  final int? customerId;
  final String customerName;
  final double quantity;
  final String unit;
  final double pricePerUnit;
  final double saleTotal;
  final double? purchaseCostPerUnit;
  final double? margin;

  const ProductFlowEntry({
    required this.lineItemId,
    required this.documentId,
    required this.documentNumber,
    required this.date,
    this.itemId,
    required this.itemName,
    this.hsnSacCode,
    this.vendorId,
    required this.vendorName,
    this.customerId,
    required this.customerName,
    required this.quantity,
    required this.unit,
    required this.pricePerUnit,
    required this.saleTotal,
    this.purchaseCostPerUnit,
    this.margin,
  });
}

/// Entry representing a purchase of an item from a vendor.
class ItemPurchaseFlowEntry {
  final int purchaseBillId;
  final String billNumber;
  final DateTime date;
  final int? vendorId;
  final String vendorName;
  final double quantity;
  final String unit;
  final double pricePerUnit;
  final double lineTotal;

  const ItemPurchaseFlowEntry({
    required this.purchaseBillId,
    required this.billNumber,
    required this.date,
    this.vendorId,
    required this.vendorName,
    required this.quantity,
    required this.unit,
    required this.pricePerUnit,
    required this.lineTotal,
  });
}

/// Entry representing a sale of an item to a customer.
class ItemSaleFlowEntry {
  final int documentId;
  final String invoiceNumber;
  final DateTime date;
  final int? customerId;
  final String customerName;
  final int? vendorId;
  final String vendorName;
  final double quantity;
  final String unit;
  final double pricePerUnit;
  final double lineTotal;

  const ItemSaleFlowEntry({
    required this.documentId,
    required this.invoiceNumber,
    required this.date,
    this.customerId,
    required this.customerName,
    this.vendorId,
    required this.vendorName,
    required this.quantity,
    required this.unit,
    required this.pricePerUnit,
    required this.lineTotal,
  });
}

/// Full product flow history for a single catalog item.
class ItemFlowHistory {
  final Item? item;
  final String? preferredVendorName;
  final List<ItemPurchaseFlowEntry> purchases;
  final List<ItemSaleFlowEntry> sales;
  final double totalPurchasedQty;
  final double totalSoldQty;
  final double totalPurchaseAmount;
  final double totalSaleAmount;
  final double? averagePurchasePrice;

  const ItemFlowHistory({
    this.item,
    this.preferredVendorName,
    required this.purchases,
    required this.sales,
    required this.totalPurchasedQty,
    required this.totalSoldQty,
    required this.totalPurchaseAmount,
    required this.totalSaleAmount,
    this.averagePurchasePrice,
  });
}

// ── Filter Notifier Providers ────────────────────────────────────────────────

class ProductFlowSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';
  void setQuery(String query) => state = query;
  void clear() => state = '';
}

final productFlowSearchQueryProvider = NotifierProvider<ProductFlowSearchQueryNotifier, String>(
  ProductFlowSearchQueryNotifier.new,
);

class ProductFlowVendorFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void setVendor(String? v) => state = v;
}

final productFlowVendorFilterProvider = NotifierProvider<ProductFlowVendorFilterNotifier, String?>(
  ProductFlowVendorFilterNotifier.new,
);

class ProductFlowCustomerFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void setCustomer(String? c) => state = c;
}

final productFlowCustomerFilterProvider = NotifierProvider<ProductFlowCustomerFilterNotifier, String?>(
  ProductFlowCustomerFilterNotifier.new,
);

class ProductFlowItemFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void setItem(String? i) => state = i;
}

final productFlowItemFilterProvider = NotifierProvider<ProductFlowItemFilterNotifier, String?>(
  ProductFlowItemFilterNotifier.new,
);

class DateTimeRange {
  final DateTime start;
  final DateTime end;
  const DateTimeRange({required this.start, required this.end});
}

class ProductFlowDateRangeFilterNotifier extends Notifier<DateTimeRange?> {
  @override
  DateTimeRange? build() => null;
  void setRange(DateTimeRange? r) => state = r;
}

final productFlowDateRangeFilterProvider = NotifierProvider<ProductFlowDateRangeFilterNotifier, DateTimeRange?>(
  ProductFlowDateRangeFilterNotifier.new,
);

// ── Raw Product Flow Provider ─────────────────────────────────────────────────

final allProductFlowEntriesProvider = FutureProvider<List<ProductFlowEntry>>((ref) async {
  final docsDao = ref.watch(documentsDaoProvider);
  final pbDao = ref.watch(purchaseBillsDaoProvider);
  final itemsDao = ref.watch(itemsDaoProvider);
  final suppliersDao = ref.watch(suppliersDaoProvider);

  final suppliers = await suppliersDao.getAllSuppliers();
  final supplierMap = {for (final s in suppliers) s.id: s.name};

  // 1. Fetch all Invoices
  final allDocs = await docsDao.getAllDocuments();
  final invoices = allDocs.where((d) => d.type == 'invoice').toList();
  if (invoices.isEmpty) return [];

  final docMap = {for (final doc in invoices) doc.id: doc};

  // 2. Fetch all document line items for invoices
  final allLineItems = <DocumentLineItem>[];
  for (final doc in invoices) {
    final lines = await docsDao.getLineItemsForDocument(doc.id);
    allLineItems.addAll(lines);
  }

  // 3. Fetch purchase bills and items for cost matching
  final purchaseBills = await pbDao.getAllPurchaseBills();

  final allItems = await itemsDao.getAllItems();
  final itemMap = {for (final it in allItems) it.id: it};

  // Build item+vendor -> unit cost map (latest purchase cost)
  final costMap = <String, double>{};
  for (final pb in purchaseBills) {
    final pbWithLines = await pbDao.getPurchaseBillWithLines(pb.id);
    if (pbWithLines != null) {
      for (final pl in pbWithLines.lineItems) {
        if (pl.itemId != null) {
          final key = '${pl.itemId}_${pb.supplierId}';
          costMap[key] = pl.pricePerUnit;
        }
      }
    }
  }

  final entries = <ProductFlowEntry>[];
  for (final line in allLineItems) {
    final doc = docMap[line.documentId];
    if (doc == null) continue;

    final catalogItem = line.itemId != null ? itemMap[line.itemId] : null;
    final prefVendorName = catalogItem?.preferredVendorId != null
        ? supplierMap[catalogItem!.preferredVendorId]
        : null;

    final effectiveVendorId = line.vendorId ?? catalogItem?.preferredVendorId;
    final effectiveVendorName = (line.vendorName != null && line.vendorName!.isNotEmpty)
        ? line.vendorName!
        : (prefVendorName ?? 'Unassigned Vendor');

    double? costPerUnit;
    if (line.itemId != null && effectiveVendorId != null) {
      costPerUnit = costMap['${line.itemId}_$effectiveVendorId'];
    }
    costPerUnit ??= catalogItem?.lastPurchasePrice;

    final saleTotal = line.lineTotal > 0 ? line.lineTotal : (line.quantity * line.pricePerUnit);
    final margin = costPerUnit != null ? (saleTotal - (costPerUnit * line.quantity)) : null;

    entries.add(
      ProductFlowEntry(
        lineItemId: line.id,
        documentId: doc.id,
        documentNumber: doc.documentNumber,
        date: doc.date,
        itemId: line.itemId,
        itemName: line.itemName,
        hsnSacCode: line.hsnSacCode ?? catalogItem?.hsnSacCode,
        vendorId: effectiveVendorId,
        vendorName: effectiveVendorName,
        customerId: doc.customerId,
        customerName: doc.customerName,
        quantity: line.quantity,
        unit: line.unit,
        pricePerUnit: line.pricePerUnit,
        saleTotal: saleTotal,
        purchaseCostPerUnit: costPerUnit,
        margin: margin,
      ),
    );
  }

  entries.sort((a, b) => b.date.compareTo(a.date));
  return entries;
});

// ── Filtered Product Flow Provider ───────────────────────────────────────────

final filteredProductFlowProvider = Provider<AsyncValue<List<ProductFlowEntry>>>((ref) {
  final asyncAll = ref.watch(allProductFlowEntriesProvider);
  final search = ref.watch(productFlowSearchQueryProvider).trim().toLowerCase();
  final vendorFilter = ref.watch(productFlowVendorFilterProvider);
  final customerFilter = ref.watch(productFlowCustomerFilterProvider);
  final itemFilter = ref.watch(productFlowItemFilterProvider);
  final dateRange = ref.watch(productFlowDateRangeFilterProvider);

  return asyncAll.whenData((list) {
    return list.where((entry) {
      if (search.isNotEmpty) {
        final matchesSearch = entry.itemName.toLowerCase().contains(search) ||
            entry.vendorName.toLowerCase().contains(search) ||
            entry.customerName.toLowerCase().contains(search) ||
            entry.documentNumber.toLowerCase().contains(search);
        if (!matchesSearch) return false;
      }
      if (vendorFilter != null && vendorFilter.isNotEmpty) {
        if (entry.vendorName.toLowerCase() != vendorFilter.toLowerCase()) return false;
      }
      if (customerFilter != null && customerFilter.isNotEmpty) {
        if (entry.customerName.toLowerCase() != customerFilter.toLowerCase()) return false;
      }
      if (itemFilter != null && itemFilter.isNotEmpty) {
        if (entry.itemName.toLowerCase() != itemFilter.toLowerCase()) return false;
      }
      if (dateRange != null) {
        final start = dateRange.start;
        final end = dateRange.end.add(const Duration(days: 1));
        if (entry.date.isBefore(start) || entry.date.isAfter(end)) return false;
      }
      return true;
    }).toList();
  });
});

// ── Item Flow History Provider (Per-Item Drilldown) ─────────────────────────

final itemFlowHistoryProvider = FutureProvider.family<ItemFlowHistory, int>((ref, itemId) async {
  final itemsDao = ref.watch(itemsDaoProvider);
  final docsDao = ref.watch(documentsDaoProvider);
  final pbDao = ref.watch(purchaseBillsDaoProvider);
  final suppliersDao = ref.watch(suppliersDaoProvider);

  final suppliers = await suppliersDao.getAllSuppliers();
  final supplierMap = {for (final s in suppliers) s.id: s.name};

  final item = await itemsDao.getItemById(itemId);
  final prefVendorName = item?.preferredVendorId != null ? supplierMap[item!.preferredVendorId] : null;

  // 1. Purchased From history
  final purchases = <ItemPurchaseFlowEntry>[];
  final allPbs = await pbDao.getAllPurchaseBills();
  for (final pb in allPbs) {
    final pbWithLines = await pbDao.getPurchaseBillWithLines(pb.id);
    if (pbWithLines != null) {
      for (final line in pbWithLines.lineItems) {
        if (line.itemId == itemId) {
          final vendorName = supplierMap[pb.supplierId] ?? 'Supplier #${pb.supplierId}';
          purchases.add(
            ItemPurchaseFlowEntry(
              purchaseBillId: pb.id,
              billNumber: pb.billNumber,
              date: pb.date,
              vendorId: pb.supplierId,
              vendorName: vendorName,
              quantity: line.quantity,
              unit: line.unit,
              pricePerUnit: line.pricePerUnit,
              lineTotal: line.lineTotal > 0 ? line.lineTotal : (line.quantity * line.pricePerUnit),
            ),
          );
        }
      }
    }
  }
  purchases.sort((a, b) => b.date.compareTo(a.date));

  // 2. Sold To history
  final sales = <ItemSaleFlowEntry>[];
  final allDocs = await docsDao.getAllDocuments();
  final invoices = allDocs.where((d) => d.type == 'invoice').toList();
  for (final doc in invoices) {
    final lines = await docsDao.getLineItemsForDocument(doc.id);
    for (final line in lines) {
      if (line.itemId == itemId) {
        final vendorName = (line.vendorName != null && line.vendorName!.isNotEmpty)
            ? line.vendorName!
            : (prefVendorName ?? 'Unassigned Vendor');
        sales.add(
          ItemSaleFlowEntry(
            documentId: doc.id,
            invoiceNumber: doc.documentNumber,
            date: doc.date,
            customerId: doc.customerId,
            customerName: doc.customerName,
            vendorId: line.vendorId ?? item?.preferredVendorId,
            vendorName: vendorName,
            quantity: line.quantity,
            unit: line.unit,
            pricePerUnit: line.pricePerUnit,
            lineTotal: line.lineTotal > 0 ? line.lineTotal : (line.quantity * line.pricePerUnit),
          ),
        );
      }
    }
  }
  sales.sort((a, b) => b.date.compareTo(a.date));

  double totalPurchasedQty = 0.0;
  double totalPurchaseAmount = 0.0;
  for (final p in purchases) {
    totalPurchasedQty += p.quantity;
    totalPurchaseAmount += p.lineTotal;
  }

  double totalSoldQty = 0.0;
  double totalSaleAmount = 0.0;
  for (final s in sales) {
    totalSoldQty += s.quantity;
    totalSaleAmount += s.lineTotal;
  }

  final avgPurchase = totalPurchasedQty > 0 ? (totalPurchaseAmount / totalPurchasedQty) : item?.lastPurchasePrice;

  return ItemFlowHistory(
    item: item,
    preferredVendorName: prefVendorName,
    purchases: purchases,
    sales: sales,
    totalPurchasedQty: totalPurchasedQty,
    totalSoldQty: totalSoldQty,
    totalPurchaseAmount: totalPurchaseAmount,
    totalSaleAmount: totalSaleAmount,
    averagePurchasePrice: avgPurchase,
  );
});
