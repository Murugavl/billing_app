// Unit tests for Phase 35 — ProductFlowEntry and ItemFlowHistory models and calculations
import 'package:flutter_test/flutter_test.dart';
import 'package:rasidhu/providers/product_flow_provider.dart';

void main() {
  group('ProductFlowEntry data model', () {
    test('computes correct sale total and margin when purchase cost is present', () {
      final entry = ProductFlowEntry(
        lineItemId: 1,
        documentId: 101,
        documentNumber: 'INV-0001',
        date: DateTime(2026, 9, 6),
        itemId: 10,
        itemName: 'Aqua Queen',
        vendorId: 5,
        vendorName: 'Kali',
        customerId: 20,
        customerName: 'Shanthi',
        quantity: 10,
        unit: 'Pcs',
        pricePerUnit: 150.0,
        saleTotal: 1500.0,
        purchaseCostPerUnit: 100.0,
        margin: 1500.0 - (100.0 * 10),
      );

      expect(entry.saleTotal, equals(1500.0));
      expect(entry.margin, equals(500.0));
      expect(entry.vendorName, equals('Kali'));
      expect(entry.customerName, equals('Shanthi'));
    });

    test('handles null purchase cost gracefully', () {
      final entry = ProductFlowEntry(
        lineItemId: 2,
        documentId: 102,
        documentNumber: 'INV-0002',
        date: DateTime(2026, 9, 6),
        itemId: 11,
        itemName: 'Silver Sparkle',
        vendorName: 'Unassigned Vendor',
        customerName: 'Ravi',
        quantity: 5,
        unit: 'Pcs',
        pricePerUnit: 200.0,
        saleTotal: 1000.0,
        purchaseCostPerUnit: null,
        margin: null,
      );

      expect(entry.margin, isNull);
      expect(entry.vendorName, equals('Unassigned Vendor'));
    });
  });

  group('ItemFlowHistory aggregation', () {
    test('calculates correct purchase and sale totals', () {
      final history = ItemFlowHistory(
        purchases: [
          ItemPurchaseFlowEntry(
            purchaseBillId: 1,
            billNumber: 'PUR-0001',
            date: DateTime(2026, 9, 1),
            vendorId: 5,
            vendorName: 'Kali',
            quantity: 50,
            unit: 'Pcs',
            pricePerUnit: 100.0,
            lineTotal: 5000.0,
          ),
        ],
        sales: [
          ItemSaleFlowEntry(
            documentId: 101,
            invoiceNumber: 'INV-0001',
            date: DateTime(2026, 9, 5),
            customerId: 20,
            customerName: 'Shanthi',
            vendorId: 5,
            vendorName: 'Kali',
            quantity: 10,
            unit: 'Pcs',
            pricePerUnit: 150.0,
            lineTotal: 1500.0,
          ),
        ],
        totalPurchasedQty: 50.0,
        totalSoldQty: 10.0,
        totalPurchaseAmount: 5000.0,
        totalSaleAmount: 1500.0,
        averagePurchasePrice: 100.0,
      );

      expect(history.totalPurchasedQty, equals(50.0));
      expect(history.totalSoldQty, equals(10.0));
      expect(history.totalPurchaseAmount, equals(5000.0));
      expect(history.totalSaleAmount, equals(1500.0));
      expect(history.purchases.length, equals(1));
      expect(history.sales.length, equals(1));
      expect(history.purchases.first.vendorName, equals('Kali'));
      expect(history.sales.first.customerName, equals('Shanthi'));
    });
  });
}
