import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_theme.dart';
import '../../db/app_database.dart';
import '../../db/daos/documents_dao.dart';
import '../../services/database_provider.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/date_formatter.dart';
import '../invoices/invoice_form_screen.dart';
import '../pdf/pdf_preview_screen.dart';
import 'estimate_form_screen.dart';

class EstimateDetailScreen extends ConsumerWidget {
  const EstimateDetailScreen({super.key, required this.documentId});

  final int documentId;

  Future<void> _convertToInvoice(
    BuildContext context,
    WidgetRef ref,
    DocumentWithLines estimate,
  ) async {
    final doc = estimate.document;
    final profile = await ref.read(businessProfileDaoProvider).getProfile();
    final now = DateTime.now();
    final draft = Document(
      id: 0,
      documentNumber: '',
      type: 'invoice',
      customerId: doc.customerId,
      customerName: doc.customerName,
      customerPhone: doc.customerPhone,
      customerAddress: doc.customerAddress,
      customerGstNumber: doc.customerGstNumber,
      date: now,
      dueDate: null,
      placeOfSupply: doc.placeOfSupply,
      subtotal: doc.subtotal,
      totalDiscount: doc.totalDiscount,
      totalTax: doc.totalTax,
      grandTotal: doc.grandTotal,
      amountReceived: 0,
      balanceDue: doc.grandTotal,
      amountInWords: doc.amountInWords,
      status: 'draft',
      notes: doc.notes,
      includeBankDetails: profile?.defaultIncludeBankDetailsInvoice ?? true,
      createdAt: now,
      updatedAt: now,
    );

    await ref.read(documentsDaoProvider).updateStatus(doc.id, 'accepted');
    if (!context.mounted) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => InvoiceFormScreen(
          documentWithLines: DocumentWithLines(
            document: draft,
            lineItems: estimate.lineItems,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final dao = ref.watch(documentsDaoProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Estimate Details'),
        actions: [
          IconButton(
            tooltip: 'Preview / Share PDF',
            icon: const Icon(Icons.picture_as_pdf_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PdfPreviewScreen(documentId: documentId),
              ),
            ),
          ),
        ],
      ),
      body: StreamBuilder<DocumentWithLines?>(
        stream: dao.watchDocumentWithLines(documentId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final estimate = snapshot.data;
          if (estimate == null || estimate.document.type != 'estimate') {
            return const Center(child: Text('Estimate not found'));
          }

          final doc = estimate.document;
          final colors = Theme.of(context).colorScheme;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc.documentNumber,
                        style: GoogleFonts.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('Date: ${DateFormatter.display(doc.date)}'),
                      const SizedBox(height: 12),
                      Text(
                        doc.status.replaceAll('_', ' ').toUpperCase(),
                        style: TextStyle(
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('CUSTOMER', style: theme.textTheme.labelLarge),
                      const SizedBox(height: 6),
                      Text(doc.customerName,
                          style: theme.textTheme.titleMedium),
                      if (doc.customerPhone != null) Text(doc.customerPhone!),
                      if (doc.customerAddress != null)
                        Text(doc.customerAddress!),
                      if (doc.customerGstNumber != null)
                        Text('GSTIN: ${doc.customerGstNumber}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    for (final line in estimate.lineItems)
                      ListTile(
                        title: Text(line.itemName),
                        subtitle: Text(
                          '${line.quantity} ${line.unit} × '
                          '${CurrencyFormatter.format(line.pricePerUnit)}',
                        ),
                        trailing:
                            Text(CurrencyFormatter.format(line.lineTotal)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Grand Total', style: theme.textTheme.titleMedium),
                      Text(
                        CurrencyFormatter.format(doc.grandTotal),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit Estimate'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => EstimateFormScreen(
                            documentWithLines: estimate,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.transform_rounded),
                      label: const Text('Convert to Invoice'),
                      onPressed: () =>
                          _convertToInvoice(context, ref, estimate),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
