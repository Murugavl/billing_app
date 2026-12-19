import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../db/app_database.dart';
import '../../services/database_provider.dart';
import '../../utils/date_formatter.dart';
import '../pdf/pdf_preview_screen.dart';
import 'delivery_challan_form_screen.dart';

class DeliveryChallansScreen extends ConsumerWidget {
  const DeliveryChallansScreen({super.key});

  Future<void> _openEdit(
      BuildContext context, WidgetRef ref, Document doc) async {
    final document =
        await ref.read(documentsDaoProvider).getDocumentWithLines(doc.id);
    if (document == null || !context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DeliveryChallanFormScreen(documentWithLines: document),
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Document doc,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete ${doc.documentNumber}?'),
        content: const Text(
          'This will permanently delete the delivery challan and its items.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(documentsDaoProvider).deleteDocument(doc.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dao = ref.watch(documentsDaoProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Delivery Challans')),
      body: StreamBuilder<List<Document>>(
        stream: dao.watchDocumentsByType('challan'),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child:
                  Text('Could not load delivery challans: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final challans = snapshot.data!;
          if (challans.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_shipping_outlined,
                      size: 52,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No Delivery Challans Yet',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Create a challan to record items being delivered.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _create(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Create Delivery Challan'),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: challans.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final doc = challans[index];
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.local_shipping_outlined),
                  ),
                  title: Text(
                    doc.documentNumber,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${doc.customerName} · ${DateFormatter.display(doc.date)}',
                  ),
                  onTap: () => _openPdf(context, doc.id),
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) {
                      if (action == 'pdf') _openPdf(context, doc.id);
                      if (action == 'edit') _openEdit(context, ref, doc);
                      if (action == 'delete') _delete(context, ref, doc);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'pdf',
                        child: Text('Preview / Share PDF'),
                      ),
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context),
        icon: const Icon(Icons.add),
        label: const Text('New Challan'),
      ),
    );
  }

  void _create(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const DeliveryChallanFormScreen()),
    );
  }

  void _openPdf(BuildContext context, int documentId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(documentId: documentId),
      ),
    );
  }
}
