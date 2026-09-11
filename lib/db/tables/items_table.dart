// Table: items (product / service catalogue)
import 'package:drift/drift.dart';

class Items extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get hsnSacCode => text().withLength(max: 10).nullable()();

  /// Default unit label, e.g. "Pcs", "Nos", "Kg", "Hrs", "Ltr"
  TextColumn get defaultUnit =>
      text().withLength(max: 20).withDefault(const Constant('Pcs'))();

  /// Default selling price (INR)
  RealColumn get defaultPrice =>
      real().withDefault(const Constant(0.0))();

  /// Default tax rate — GST % (e.g. 0, 5, 12, 18, 28). Nullable = exempt/zero.
  RealColumn get defaultTaxPercent => real().nullable()();

  /// Preferred supplier/vendor for this item — soft FK (nullable, no cascade).
  /// Auto-updated whenever a Purchase Bill line for this item is saved.
  /// Can also be set manually in the Item form.
  IntColumn get preferredVendorId => integer().nullable()();

  /// Last recorded purchase cost for this item from the preferred vendor.
  /// Updated alongside preferredVendorId whenever a Purchase Bill is saved.
  RealColumn get lastPurchasePrice => real().nullable()();

  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}
