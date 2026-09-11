// Supplier Add/Edit Form Screen — with Pick from Contacts support
import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/theme/app_theme.dart';
import '../../db/app_database.dart';
import '../../providers/suppliers_provider.dart';
import '../../services/contact_picker_service.dart';
import '../../services/database_provider.dart';
import '../../widgets/app_text_field.dart';

class SupplierFormScreen extends ConsumerStatefulWidget {
  final Supplier? supplier;

  const SupplierFormScreen({super.key, this.supplier});

  @override
  ConsumerState<SupplierFormScreen> createState() => _SupplierFormScreenState();
}

class _SupplierFormScreenState extends ConsumerState<SupplierFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _gstController = TextEditingController();
  bool _isSaving = false;
  bool _isPickingContact = false;

  final _contactService = ContactPickerService();

  @override
  void initState() {
    super.initState();
    if (widget.supplier != null) {
      _nameController.text = widget.supplier!.name;
      _phoneController.text = widget.supplier!.phone;
      _addressController.text = widget.supplier!.address ?? '';
      _gstController.text = widget.supplier!.gstNumber ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _gstController.dispose();
    super.dispose();
  }

  // ── Contact Picker ────────────────────────────────────────────────────────

  Future<void> _pickFromContacts() async {
    if (_isPickingContact) return;
    setState(() => _isPickingContact = true);

    try {
      final alreadyGranted = await _contactService.hasPermission();
      if (!mounted) return;

      if (!alreadyGranted) {
        final proceedToRequest = await _showRationaleDialog();
        if (!mounted) return;
        if (!proceedToRequest) return;

        final granted = await _contactService.requestPermission();
        if (!mounted) return;

        if (!granted) {
          _showDeniedSnackBar();
          return;
        }
      }

      final picked = await _contactService.pickContact();
      if (!mounted) return;

      if (picked == null) return;

      if (picked.phones.isEmpty) {
        _showSnackBar('This contact has no phone number saved.');
        return;
      }

      final String? phone;
      if (picked.phones.length == 1) {
        phone = picked.phones.first;
      } else {
        phone = await _showPhonePickerSheet(picked.phones);
        if (!mounted) return;
        if (phone == null) return;
      }

      setState(() {
        _nameController.text = picked.name;
        _phoneController.text = phone!.replaceAll(RegExp(r'\D'), '');
      });
    } catch (e) {
      if (mounted) {
        _showSnackBar('Could not read contacts: $e');
      }
    } finally {
      if (mounted) setState(() => _isPickingContact = false);
    }
  }

  Future<bool> _showRationaleDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          icon: Icon(Icons.contacts_rounded, color: cs.primary, size: 36),
          title: Text(
            'Allow Contacts Access',
            style: GoogleFonts.inter(fontWeight: FontWeight.w700),
          ),
          content: Text(
            'Rasidhu needs access to your contacts to quickly add a '
            "supplier's name and phone number.\n\n"
            'Your contact data is never stored or shared beyond '
            'filling in this form.',
            style: GoogleFonts.inter(fontSize: 14, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Allow'),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  Future<String?> _showPhonePickerSheet(List<String> phones) async {
    return showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _PhonePickerSheet(phones: phones),
    );
  }

  void _showDeniedSnackBar() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Contacts access denied — you can still type the details below.',
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(12),
        action: SnackBarAction(
          label: 'Settings',
          onPressed: () => openAppSettings(),
        ),
      ),
    );
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(12),
      ),
    );
  }

  // ── Save Supplier ──────────────────────────────────────────────────────────

  Future<void> _saveSupplier() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final companion = SuppliersCompanion(
        id: widget.supplier != null
            ? drift.Value(widget.supplier!.id)
            : const drift.Value.absent(),
        name: drift.Value(_nameController.text.trim()),
        phone: drift.Value(_phoneController.text.trim()),
        address: drift.Value(_addressController.text.trim().isEmpty
            ? null
            : _addressController.text.trim()),
        gstNumber: drift.Value(_gstController.text.trim().isEmpty
            ? null
            : _gstController.text.trim()),
      );

      if (widget.supplier != null) {
        await ref.read(suppliersDaoProvider).updateSupplier(companion);
      } else {
        await ref.read(suppliersDaoProvider).insertSupplier(companion);
      }

      ref.invalidate(suppliersStreamProvider);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.supplier != null
                ? 'Supplier updated'
                : 'Supplier created successfully'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving supplier: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.supplier != null ? 'Edit Supplier' : 'Add Supplier'),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Pick from contacts button
              _PickFromContactsButton(
                onTap: _pickFromContacts,
                isLoading: _isPickingContact,
              ),
              const SizedBox(height: 16),

              AppTextField(
                label: 'Supplier Name *',
                controller: _nameController,
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Phone Number *',
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'GSTIN / Tax ID (Optional)',
                controller: _gstController,
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Address (Optional)',
                controller: _addressController,
                maxLines: 3,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isSaving ? null : _saveSupplier,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        widget.supplier != null
                            ? 'UPDATE SUPPLIER'
                            : 'SAVE SUPPLIER',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Sub-widgets ─────────────────────────────────────────────────────────────

class _PickFromContactsButton extends StatelessWidget {
  const _PickFromContactsButton({
    required this.onTap,
    required this.isLoading,
  });

  final VoidCallback onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(double.infinity, 48),
        side: BorderSide(color: cs.primary.withAlpha(180), width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        foregroundColor: cs.primary,
        backgroundColor: cs.primaryContainer.withAlpha(80),
      ),
      icon: isLoading
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: cs.primary,
              ),
            )
          : const Icon(Icons.contacts_rounded, size: 20),
      label: Text(
        'Pick Supplier from Contacts',
        style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    );
  }
}

class _PhonePickerSheet extends StatelessWidget {
  const _PhonePickerSheet({required this.phones});

  final List<String> phones;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select Phone Number',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'This contact has multiple phone numbers saved.',
              style: TextStyle(fontSize: 13, color: cs.onSurface.withAlpha(140)),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: phones.length,
                itemBuilder: (ctx, i) {
                  final phone = phones[i];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    leading: Icon(Icons.phone_outlined, color: cs.primary),
                    title: Text(
                      phone,
                      style: GoogleFonts.inter(fontWeight: FontWeight.w500),
                    ),
                    onTap: () => Navigator.of(ctx).pop(phone),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
