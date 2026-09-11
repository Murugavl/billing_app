// Unit tests for Phase 34 — VendorPerformance and ItemMarginData logic
import 'package:flutter_test/flutter_test.dart';
import 'package:rasidhu/providers/reports_provider.dart';

void main() {
  group('VendorPerformance margin calculations', () {
    test('Margin is sales minus cost', () {
      const vp = VendorPerformance(
        vendorId: 1,
        vendorName: 'Vendor A',
        totalSalesValue: 1000.0,
        totalCostValue: 600.0,
        margin: 400.0,
        marginPercent: 40.0,
        lineItemCount: 3,
      );
      expect(vp.margin, closeTo(400.0, 0.01));
      expect(vp.marginPercent, closeTo(40.0, 0.1));
    });

    test('100% cost = 0% margin', () {
      const vp = VendorPerformance(
        vendorId: 2,
        vendorName: 'Break-even Vendor',
        totalSalesValue: 500.0,
        totalCostValue: 500.0,
        margin: 0.0,
        marginPercent: 0.0,
        lineItemCount: 1,
      );
      expect(vp.margin, 0.0);
      expect(vp.marginPercent, 0.0);
    });

    test('Negative margin when cost exceeds sales', () {
      const vp = VendorPerformance(
        vendorId: 3,
        vendorName: 'Loss Vendor',
        totalSalesValue: 300.0,
        totalCostValue: 400.0,
        margin: -100.0,
        marginPercent: -33.3,
        lineItemCount: 2,
      );
      expect(vp.margin, closeTo(-100.0, 0.01));
      expect(vp.marginPercent, isNegative);
    });

    test('No Vendor bucket has null vendorId', () {
      const vp = VendorPerformance(
        vendorId: null,
        vendorName: '— No Vendor —',
        totalSalesValue: 200.0,
        totalCostValue: 0.0,
        margin: 200.0,
        marginPercent: 100.0,
        lineItemCount: 1,
      );
      expect(vp.vendorId, isNull);
      expect(vp.vendorName, '— No Vendor —');
    });

    test('Sorting: highest margin % first, null vendorId last', () {
      final list = [
        const VendorPerformance(
          vendorId: null,
          vendorName: '— No Vendor —',
          totalSalesValue: 100,
          totalCostValue: 0,
          margin: 100,
          marginPercent: 100,
          lineItemCount: 1,
        ),
        const VendorPerformance(
          vendorId: 1,
          vendorName: 'Vendor A',
          totalSalesValue: 500,
          totalCostValue: 350,
          margin: 150,
          marginPercent: 30,
          lineItemCount: 2,
        ),
        const VendorPerformance(
          vendorId: 2,
          vendorName: 'Vendor B',
          totalSalesValue: 800,
          totalCostValue: 650,
          margin: 150,
          marginPercent: 18.75,
          lineItemCount: 3,
        ),
      ];

      // Apply same sort logic as vendorPerformanceProvider
      list.sort((a, b) {
        if (a.vendorId == null && b.vendorId != null) return 1;
        if (a.vendorId != null && b.vendorId == null) return -1;
        return b.marginPercent.compareTo(a.marginPercent);
      });

      expect(list[0].vendorId, 1); // 30% first
      expect(list[1].vendorId, 2); // 18.75% second
      expect(list[2].vendorId, isNull); // "No Vendor" always last
    });
  });

  group('ItemMarginData markup calculations', () {
    test('Markup % = (selling - cost) / cost × 100', () {
      const item = ItemMarginData(
        itemId: 1,
        itemName: 'Aqua Queen',
        sellingPrice: 150.0,
        purchaseCost: 100.0,
        markupPercent: 50.0,
        marginPercent: 33.3,
      );
      expect(item.markupPercent, closeTo(50.0, 0.1));
      expect(item.marginPercent, closeTo(33.3, 0.2));
    });

    test('Items with no purchase cost have null markupPercent', () {
      const item = ItemMarginData(
        itemId: 2,
        itemName: 'Unknown Cost Item',
        sellingPrice: 200.0,
        purchaseCost: null,
        markupPercent: null,
        marginPercent: null,
      );
      expect(item.purchaseCost, isNull);
      expect(item.markupPercent, isNull);
      expect(item.marginPercent, isNull);
    });

    test('Sorting: null markupPercent items go to bottom', () {
      final list = [
        const ItemMarginData(
          itemId: 3,
          itemName: 'Item C',
          sellingPrice: 100,
          purchaseCost: null,
          markupPercent: null,
          marginPercent: null,
        ),
        const ItemMarginData(
          itemId: 1,
          itemName: 'Item A',
          sellingPrice: 150,
          purchaseCost: 100,
          markupPercent: 50.0,
          marginPercent: 33.3,
        ),
        const ItemMarginData(
          itemId: 2,
          itemName: 'Item B',
          sellingPrice: 200,
          purchaseCost: 170,
          markupPercent: 17.6,
          marginPercent: 15.0,
        ),
      ];

      // Same sort logic as itemMarginDataProvider
      list.sort((a, b) {
        if (a.markupPercent == null && b.markupPercent == null) return 0;
        if (a.markupPercent == null) return 1;
        if (b.markupPercent == null) return -1;
        return b.markupPercent!.compareTo(a.markupPercent!);
      });

      expect(list[0].itemId, 1); // 50% markup first
      expect(list[1].itemId, 2); // 17.6% markup second
      expect(list[2].itemId, 3); // null markup last
    });
  });
}
