import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasidhu/db/app_database.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  Future<int> insertInvoice() {
    return database.into(database.documents).insert(
          DocumentsCompanion.insert(
            documentNumber: 'INV-0001',
            type: 'invoice',
            customerName: 'Customer',
            date: DateTime(2026, 12, 1),
            grandTotal: const Value(100),
            amountReceived: const Value(50),
            balanceDue: const Value(50),
            status: const Value('partially_paid'),
          ),
        );
  }

  test('deleting a payment recalculates invoice totals and status', () async {
    final documentId = await insertInvoice();
    final paymentId = await database.into(database.payments).insert(
          PaymentsCompanion.insert(
            documentId: documentId,
            amount: const Value(50),
            date: DateTime(2026, 12, 1),
            method: const Value('cash'),
          ),
        );

    expect(await database.paymentsDao.deletePayment(paymentId), 1);
    final invoice = await (database.select(database.documents)
          ..where((t) => t.id.equals(documentId)))
        .getSingle();
    expect(invoice.amountReceived, 0);
    expect(invoice.balanceDue, 100);
    expect(invoice.status, 'sent');
  });

  test('deleting an invoice removes its payment history', () async {
    final documentId = await insertInvoice();
    await database.into(database.payments).insert(
          PaymentsCompanion.insert(
            documentId: documentId,
            amount: const Value(50),
            date: DateTime(2026, 12, 1),
            method: const Value('cash'),
          ),
        );

    await database.documentsDao.deleteDocument(documentId);

    expect(await database.select(database.payments).get(), isEmpty);
    expect(await database.select(database.documents).get(), isEmpty);
  });

  test('deleting a purchase bill cascades to lines and payments', () async {
    final supplierId = await database.into(database.suppliers).insert(
          SuppliersCompanion.insert(name: 'Supplier', phone: '1234567890'),
        );
    final billId = await database.into(database.purchaseBills).insert(
          PurchaseBillsCompanion.insert(
            billNumber: 'PUR-0001',
            supplierId: supplierId,
            date: DateTime(2026, 12, 1),
            subtotal: 10,
            totalTax: 0,
            grandTotal: 10,
            balanceDue: 10,
          ),
        );
    await database.into(database.purchaseLineItems).insert(
          PurchaseLineItemsCompanion.insert(
            purchaseBillId: billId,
            itemName: 'Item',
            quantity: 1,
            pricePerUnit: 10,
            lineTotal: 10,
          ),
        );
    await database.into(database.purchasePayments).insert(
          PurchasePaymentsCompanion.insert(
            purchaseBillId: billId,
            amount: 2,
            date: DateTime(2026, 12, 1),
            method: 'cash',
          ),
        );

    await database.purchaseBillsDao.deletePurchaseBill(billId);

    expect(await database.select(database.purchaseLineItems).get(), isEmpty);
    expect(await database.select(database.purchasePayments).get(), isEmpty);
  });
}
