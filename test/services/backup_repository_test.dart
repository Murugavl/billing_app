import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasidhu/db/app_database.dart';
import 'package:rasidhu/services/backup_repository.dart';

void main() {
  late AppDatabase database;
  late BackupRepository repository;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = BackupRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('round-trips purchase and vendor traceability data', () async {
    await database.into(database.businessProfile).insert(
          BusinessProfileCompanion.insert(businessName: 'Test Business'),
        );
    final supplierId = await database.into(database.suppliers).insert(
          SuppliersCompanion.insert(name: 'Supplier', phone: '1234567890'),
        );
    final itemId = await database.into(database.items).insert(
          ItemsCompanion.insert(
            name: 'Valve',
            preferredVendorId: Value(supplierId),
            lastPurchasePrice: const Value(20),
          ),
        );
    final customerId = await database.into(database.customers).insert(
          CustomersCompanion.insert(name: 'Customer'),
        );
    final documentId = await database.into(database.documents).insert(
          DocumentsCompanion.insert(
            documentNumber: 'INV-0001',
            type: 'invoice',
            customerName: 'Customer',
            customerId: Value(customerId),
            date: DateTime(2026, 12, 1),
            dueDate: Value(DateTime(2026, 12, 31)),
          ),
        );
    await database.into(database.documentLineItems).insert(
          DocumentLineItemsCompanion.insert(
            documentId: documentId,
            itemName: 'Valve',
            vendorId: Value(supplierId),
            vendorName: const Value('Supplier snapshot'),
          ),
        );

    final billId = await database.into(database.purchaseBills).insert(
          PurchaseBillsCompanion.insert(
            billNumber: 'PUR-0001',
            supplierId: supplierId,
            date: DateTime(2026, 12, 1),
            subtotal: 40,
            totalTax: 7.2,
            grandTotal: 47.2,
            balanceDue: 47.2,
          ),
        );
    await database.into(database.purchaseLineItems).insert(
          PurchaseLineItemsCompanion.insert(
            purchaseBillId: billId,
            itemId: Value(itemId),
            itemName: 'Valve',
            quantity: 2,
            pricePerUnit: 20,
            taxAmount: const Value(7.2),
            lineTotal: 47.2,
          ),
        );
    await database.into(database.purchasePayments).insert(
          PurchasePaymentsCompanion.insert(
            purchaseBillId: billId,
            amount: 10,
            date: DateTime(2026, 12, 1),
            method: 'cash',
          ),
        );

    final backup = await repository.exportDatabaseToJson();
    await repository.restoreDatabaseFromJson(backup);

    final restoredItem = (await database.select(database.items).getSingle());
    final restoredLine =
        (await database.select(database.documentLineItems).getSingle());
    final restoredDocument =
        (await database.select(database.documents).getSingle());
    expect(restoredItem.preferredVendorId, supplierId);
    expect(restoredItem.lastPurchasePrice, 20);
    expect(restoredLine.vendorId, supplierId);
    expect(restoredLine.vendorName, 'Supplier snapshot');
    expect(restoredDocument.dueDate, DateTime(2026, 12, 31));
    expect(await database.select(database.suppliers).get(), hasLength(1));
    expect(await database.select(database.purchaseBills).get(), hasLength(1));
    expect(
        await database.select(database.purchaseLineItems).get(), hasLength(1));
    expect(
        await database.select(database.purchasePayments).get(), hasLength(1));

    final decoded = jsonDecode(backup) as Map<String, dynamic>;
    expect(decoded['schemaVersion'], database.schemaVersion);
  });

  test('restores legacy local backup payloads', () async {
    final legacy = jsonEncode({
      'app': 'rasidhu',
      'version': 1,
      'exportedAt': '2026-12-01T10:00:00.000',
      'businessProfile': {'id': 1, 'businessName': 'Legacy Business'},
      'customers': [],
      'items': [],
      'documents': [
        {
          'id': 1,
          'documentNumber': 'INV-0001',
          'type': 'invoice',
          'customerName': 'Legacy Customer',
          'date': '2026-12-01T10:00:00.000',
          'subtotal': 100,
          'totalDiscount': 0,
          'totalTax': 0,
          'grandTotal': 100,
          'status': 'sent',
          'createdAt': '2026-12-01T10:00:00.000',
          'updatedAt': '2026-12-01T10:00:00.000',
        },
      ],
      'lineItems': [
        {
          'id': 1,
          'documentId': 1,
          'itemName': 'Legacy Item',
          'quantity': 1,
          'unit': 'Pcs',
          'pricePerUnit': 100,
          'discountPercent': 0,
          'discountAmount': 0,
          'taxableAmount': 100,
          'taxPercent': 0,
          'taxAmount': 0,
          'lineTotal': 100,
          'sortOrder': 0,
        },
      ],
      'payments': [],
    });

    await repository.restoreDatabaseFromJson(legacy);

    expect(await database.select(database.documents).get(), hasLength(1));
    expect(
        await database.select(database.documentLineItems).get(), hasLength(1));
    expect(
        (await database.select(database.businessProfile).getSingle())
            .businessName,
        'Legacy Business');
  });
}
