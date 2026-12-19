import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../db/app_database.dart';
import '../../db/daos/documents_dao.dart';
import '../../providers/items_provider.dart';
import '../../services/database_provider.dart';
import '../../utils/date_formatter.dart';
import '../../widgets/customer_picker_sheet.dart';
import '../../widgets/section_card.dart';

class DeliveryChallanFormScreen extends ConsumerStatefulWidget {
  const DeliveryChallanFormScreen({super.key, this.documentWithLines});

  final DocumentWithLines? documentWithLines;

  @override
  ConsumerState<DeliveryChallanFormScreen> createState() =>
      _DeliveryChallanFormScreenState();
}

class _DeliveryChallanFormScreenState
    extends ConsumerState<DeliveryChallanFormScreen> {
  Customer? _customer;
  late String _challanNumber;
  late DateTime _date;
  late final TextEditingController _notesController;
  final List<_ChallanLine> _lines = [];
  bool _includeBankDetails = true;
  bool _isLoading = true;
  bool _isSaving = false;

  bool get _isEditing => widget.documentWithLines != null;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController();
    _loadData();
  }

  Future<void> _loadData() async {
    final dao = ref.read(documentsDaoProvider);
    final profile = await ref.read(businessProfileDaoProvider).getProfile();
    final existing = widget.documentWithLines;

    if (existing == null) {
      _challanNumber = await dao.nextDocumentNumber('challan');
      _date = DateTime.now();
      _includeBankDetails = profile?.defaultIncludeBankDetailsInvoice ?? true;
    } else {
      final doc = existing.document;
      _challanNumber = doc.documentNumber;
      _date = doc.date;
      _includeBankDetails = doc.includeBankDetails;
      _notesController.text = doc.notes ?? '';
      if (doc.customerId != null) {
        _customer = await ref
            .read(customersDaoProvider)
            .getCustomerById(doc.customerId!);
      }
      _lines.addAll(existing.lineItems.map(_ChallanLine.fromLineItem));
    }

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickCustomer() async {
    final selected = await showModalBottomSheet<Customer>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const CustomerPickerSheet(),
    );
    if (selected != null) setState(() => _customer = selected);
  }

  Future<void> _editLine([int? index]) async {
    final line = await showDialog<_ChallanLine>(
      context: context,
      builder: (_) => _DeliveryChallanLineDialog(
        initialLine: index == null ? null : _lines[index],
      ),
    );
    if (line == null) return;
    setState(() {
      if (index == null) {
        _lines.add(line);
      } else {
        _lines[index] = line;
      }
    });
  }

  Future<void> _save() async {
    if (_customer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a customer')),
      );
      return;
    }
    if (_lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one item')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final dao = ref.read(documentsDaoProvider);
      if (!_isEditing) {
        _challanNumber = await dao.consumeNextDocumentNumber(
          'challan',
          date: _date,
        );
      }
      final existing = widget.documentWithLines?.document;
      final document = DocumentsCompanion(
        id: existing == null ? const Value.absent() : Value(existing.id),
        documentNumber: Value(_challanNumber),
        type: const Value('challan'),
        customerId: Value(_customer!.id),
        customerName: Value(_customer!.name),
        customerPhone: Value(_customer!.phone),
        customerAddress: Value(_customer!.address),
        customerGstNumber: Value(_customer!.gstNumber),
        date: Value(_date),
        subtotal: const Value(0),
        totalDiscount: const Value(0),
        totalTax: const Value(0),
        grandTotal: const Value(0),
        status: const Value('draft'),
        notes: Value(
          _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
        ),
        includeBankDetails: Value(_includeBankDetails),
        createdAt: existing == null
            ? Value(DateTime.now())
            : Value(existing.createdAt),
        updatedAt: Value(DateTime.now()),
      );
      final lines = _lines.map((line) {
        return DocumentLineItemsCompanion(
          itemId: Value(line.itemId),
          itemType: const Value('product'),
          itemName: Value(line.itemName),
          hsnSacCode: Value(line.hsnSacCode),
          quantity: Value(line.quantity.toDouble()),
          unit: Value(line.unit),
          pricePerUnit: const Value(0),
          discountPercent: const Value(0),
          discountAmount: const Value(0),
          taxableAmount: const Value(0),
          taxPercent: const Value(0),
          taxAmount: const Value(0),
          lineTotal: const Value(0),
        );
      }).toList();

      if (existing == null) {
        await dao.insertDocumentWithLines(doc: document, lines: lines);
      } else {
        await dao.updateDocumentWithLines(doc: document, lines: lines);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save delivery challan: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Delivery Challan')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title:
            Text(_isEditing ? 'Edit Delivery Challan' : 'New Delivery Challan'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionCard(
            title: 'CHALLAN DETAILS',
            icon: Icons.local_shipping_outlined,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Challan Number'),
                subtitle: Text(
                  _challanNumber,
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                ),
                trailing: const Icon(Icons.numbers_rounded),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Date'),
                subtitle: Text(DateFormatter.display(_date)),
                trailing: const Icon(Icons.calendar_today_rounded),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Customer'),
                subtitle: Text(_customer?.name ?? 'Select a customer'),
                trailing: const Icon(Icons.person_search_rounded),
                onTap: _pickCustomer,
              ),
            ],
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'ITEMS',
            icon: Icons.inventory_2_outlined,
            trailing: TextButton.icon(
              onPressed: () => _editLine(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Item'),
            ),
            children: [
              if (_lines.isEmpty)
                Text(
                  'Add the items and quantities being delivered.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: cs.onSurfaceVariant),
                )
              else ...[
                const Row(
                  children: [
                    SizedBox(width: 34, child: Text('SI No.')),
                    Expanded(child: Text('Item')),
                    Text('Quantity'),
                  ],
                ),
                const Divider(),
                for (var i = 0; i < _lines.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: SizedBox(
                      width: 34,
                      child: Text('${i + 1}'),
                    ),
                    title: Text(_lines[i].itemName),
                    subtitle: _lines[i].hsnSacCode == null
                        ? null
                        : Text('HSN/SAC: ${_lines[i].hsnSacCode}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${_lines[i].quantity} ${_lines[i].unit}'),
                        IconButton(
                          tooltip: 'Edit item',
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => _editLine(i),
                        ),
                        IconButton(
                          tooltip: 'Remove item',
                          icon: Icon(Icons.delete_outline, color: cs.error),
                          onPressed: () => setState(() => _lines.removeAt(i)),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'PDF OPTIONS & NOTES',
            icon: Icons.settings_outlined,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Include Bank Details on PDF'),
                subtitle: const Text(
                  'Show the bank details from your Business Profile.',
                ),
                value: _includeBankDetails,
                onChanged: (value) =>
                    setState(() => _includeBankDetails = value),
              ),
              TextField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notes',
                  hintText: 'Optional delivery or handling notes',
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label:
                  Text(_isEditing ? 'Update Challan' : 'Save Delivery Challan'),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _ChallanLine {
  const _ChallanLine({
    required this.itemId,
    required this.itemName,
    required this.quantity,
    required this.unit,
    this.hsnSacCode,
  });

  final int? itemId;
  final String itemName;
  final int quantity;
  final String unit;
  final String? hsnSacCode;

  factory _ChallanLine.fromLineItem(DocumentLineItem line) => _ChallanLine(
        itemId: line.itemId,
        itemName: line.itemName,
        quantity: line.quantity.round(),
        unit: line.unit,
        hsnSacCode: line.hsnSacCode,
      );
}

class _DeliveryChallanLineDialog extends ConsumerStatefulWidget {
  const _DeliveryChallanLineDialog({this.initialLine});

  final _ChallanLine? initialLine;

  @override
  ConsumerState<_DeliveryChallanLineDialog> createState() =>
      _DeliveryChallanLineDialogState();
}

class _DeliveryChallanLineDialogState
    extends ConsumerState<_DeliveryChallanLineDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _quantityController;
  late final TextEditingController _customNameController;
  late final TextEditingController _customUnitController;
  Item? _selectedItem;
  late bool _isCustomItem;

  @override
  void initState() {
    super.initState();
    _quantityController = TextEditingController(
      text: widget.initialLine?.quantity.toString() ?? '1',
    );
    _isCustomItem =
        widget.initialLine != null && widget.initialLine!.itemId == null;
    _customNameController = TextEditingController(
      text: _isCustomItem ? widget.initialLine?.itemName ?? '' : '',
    );
    _customUnitController = TextEditingController(
      text: _isCustomItem ? widget.initialLine?.unit ?? 'Pcs' : 'Pcs',
    );
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _customNameController.dispose();
    _customUnitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(itemsStreamProvider);
    final items = itemsAsync.asData?.value ?? const <Item>[];
    _selectedItem ??= items.where((item) {
      return item.id == widget.initialLine?.itemId;
    }).firstOrNull;

    return AlertDialog(
      title: Text(widget.initialLine == null ? 'Add Item' : 'Edit Item'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Catalogue')),
                ButtonSegment(value: true, label: Text('Custom item')),
              ],
              selected: {_isCustomItem},
              onSelectionChanged: (selection) =>
                  setState(() => _isCustomItem = selection.first),
            ),
            const SizedBox(height: 12),
            if (_isCustomItem) ...[
              TextFormField(
                controller: _customNameController,
                decoration: const InputDecoration(labelText: 'Item name'),
                textCapitalization: TextCapitalization.sentences,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter an item name'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _customUnitController,
                decoration: const InputDecoration(labelText: 'Unit'),
                textCapitalization: TextCapitalization.words,
              ),
            ] else if (itemsAsync.isLoading) ...[
              const Center(child: CircularProgressIndicator()),
            ] else if (items.isEmpty) ...[
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'No catalogue items found. Choose Custom item to enter a name.',
                ),
              ),
            ] else ...[
              DropdownButtonFormField<Item>(
                initialValue: _selectedItem,
                decoration: const InputDecoration(labelText: 'Item'),
                items: items
                    .map(
                      (item) => DropdownMenuItem(
                        value: item,
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (item) => setState(() => _selectedItem = item),
                validator: (item) => item == null ? 'Select an item' : null,
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _quantityController,
              decoration: const InputDecoration(labelText: 'Quantity'),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (value) {
                final quantity = int.tryParse(value ?? '');
                return quantity == null || quantity <= 0
                    ? 'Enter a whole quantity greater than zero'
                    : null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: itemsAsync.isLoading || (!_isCustomItem && items.isEmpty)
              ? null
              : () {
                  if (!_formKey.currentState!.validate()) return;
                  if (_isCustomItem) {
                    Navigator.pop(
                      context,
                      _ChallanLine(
                        itemId: null,
                        itemName: _customNameController.text.trim(),
                        quantity: int.parse(_quantityController.text.trim()),
                        unit: _customUnitController.text.trim().isEmpty
                            ? 'Pcs'
                            : _customUnitController.text.trim(),
                      ),
                    );
                  } else if (_selectedItem != null) {
                    final item = _selectedItem!;
                    Navigator.pop(
                      context,
                      _ChallanLine(
                        itemId: item.id,
                        itemName: item.name,
                        quantity: int.parse(_quantityController.text.trim()),
                        unit: item.defaultUnit,
                        hsnSacCode: item.hsnSacCode,
                      ),
                    );
                  }
                },
          child: const Text('Add'),
        ),
      ],
    );
  }
}
