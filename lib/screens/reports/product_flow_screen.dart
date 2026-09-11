// Dedicated Product Flow Screen — Vendor → Item → Customer Traceability
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/items_provider.dart';
import '../../providers/product_flow_provider.dart';
import '../../providers/suppliers_provider.dart';
import '../../services/database_provider.dart';
import '../../utils/currency_formatter.dart';
import 'item_product_flow_detail_screen.dart';

class ProductFlowScreen extends ConsumerStatefulWidget {
  const ProductFlowScreen({super.key});

  @override
  ConsumerState<ProductFlowScreen> createState() => _ProductFlowScreenState();
}

class _ProductFlowScreenState extends ConsumerState<ProductFlowScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(productFlowSearchQueryProvider);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final filteredAsync = ref.watch(filteredProductFlowProvider);
    final dateFormat = DateFormat('dd MMM yyyy');

    final selectedVendor = ref.watch(productFlowVendorFilterProvider);
    final selectedCustomer = ref.watch(productFlowCustomerFilterProvider);
    final selectedItem = ref.watch(productFlowItemFilterProvider);
    final searchQuery = ref.watch(productFlowSearchQueryProvider);

    final hasActiveFilters = selectedVendor != null ||
        selectedCustomer != null ||
        selectedItem != null ||
        searchQuery.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Flow'),
        actions: [
          if (hasActiveFilters)
            TextButton.icon(
              onPressed: () {
                _searchController.clear();
                ref.read(productFlowSearchQueryProvider.notifier).clear();
                ref.read(productFlowVendorFilterProvider.notifier).setVendor(null);
                ref.read(productFlowCustomerFilterProvider.notifier).setCustomer(null);
                ref.read(productFlowItemFilterProvider.notifier).setItem(null);
                ref.read(productFlowDateRangeFilterProvider.notifier).setRange(null);
              },
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Reset'),
            ),
        ],
      ),
      body: Column(
        children: [
          // ── Internal Privacy Badge Banner ────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: cs.secondaryContainer.withAlpha(120),
            child: Row(
              children: [
                Icon(Icons.lock_outline_rounded, size: 14, color: cs.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'INTERNAL VENDOR TO CUSTOMER TRACEABILITY — Never on Customer Bills',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurface.withAlpha(200),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Search & Filter Controls ────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                ref.read(productFlowSearchQueryProvider.notifier).setQuery(val);
              },
              decoration: InputDecoration(
                hintText: 'Search by item, vendor, customer or invoice #...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(productFlowSearchQueryProvider.notifier).clear();
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),

          // ── Filter Dropdowns Row ─────────────────────────────────────────
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                _VendorFilterChip(),
                const SizedBox(width: 8),
                _CustomerFilterChip(),
                const SizedBox(width: 8),
                _ItemFilterChip(),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // ── Main Content Area ────────────────────────────────────────────
          Expanded(
            child: filteredAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
              data: (entries) {
                if (entries.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.alt_route_rounded, size: 48, color: cs.onSurface.withAlpha(100)),
                          const SizedBox(height: 12),
                          Text(
                            hasActiveFilters ? 'No product flows match your filters' : 'No sales records found',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            hasActiveFilters
                                ? 'Try resetting or loosening your search filters.'
                                : 'Record sales invoices with line items to see the vendor-to-customer chain.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: cs.onSurface.withAlpha(140), fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                // Compute summary metrics
                double totalSales = 0.0;
                double totalMargin = 0.0;
                for (final e in entries) {
                  totalSales += e.saleTotal;
                  if (e.margin != null) {
                    totalMargin += e.margin!;
                  }
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  children: [
                    // Summary Banner Card
                    Card(
                      elevation: 0,
                      color: cs.primaryContainer.withAlpha(80),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: cs.primary.withAlpha(40)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'SOLD LINE ITEMS',
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: cs.primary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${entries.length} items',
                                    style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                            Container(width: 1, height: 32, color: cs.outline.withAlpha(60)),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(left: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'TOTAL REVENUE',
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: cs.primary),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      CurrencyFormatter.format(totalSales),
                                      style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Container(width: 1, height: 32, color: cs.outline.withAlpha(60)),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(left: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'EST. MARGIN',
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: cs.primary),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      CurrencyFormatter.format(totalMargin),
                                      style: GoogleFonts.inter(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: totalMargin >= 0 ? AppColors.success : cs.error,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Sold Item Cards
                    ...entries.map((entry) {
                      return Card(
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: cs.outline.withAlpha(60)),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: entry.itemId != null
                              ? () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ItemProductFlowDetailScreen(
                                        itemId: entry.itemId!,
                                        itemName: entry.itemName,
                                      ),
                                    ),
                                  );
                                }
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Top row: Item Name + HSN + Date
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        entry.itemName,
                                        style: GoogleFonts.inter(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      dateFormat.format(entry.date),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: cs.onSurface.withAlpha(140),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),

                                // Flow Line: Vendor (Sourced) ➔ Customer (Sold)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest.withAlpha(100),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      // Vendor
                                      Icon(Icons.storefront_rounded, size: 14, color: Colors.purple),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          entry.vendorName,
                                          style: GoogleFonts.inter(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.purple,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      // Flow arrow
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 6),
                                        child: Icon(Icons.arrow_forward_rounded, size: 16, color: cs.primary),
                                      ),
                                      // Customer
                                      Icon(Icons.person_rounded, size: 14, color: AppColors.primaryBlue),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          entry.customerName,
                                          style: GoogleFonts.inter(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.primaryBlue,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),

                                // Bottom line: Quantity, Invoice #, Price, and Margin badge
                                Row(
                                  children: [
                                    Text(
                                      '${entry.quantity} ${entry.unit} • Inv: ${entry.documentNumber}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: cs.onSurface.withAlpha(150),
                                      ),
                                    ),
                                    const Spacer(),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          CurrencyFormatter.format(entry.saleTotal),
                                          style: GoogleFonts.inter(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                        if (entry.margin != null) ...[
                                          const SizedBox(height: 2),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: (entry.margin! >= 0 ? AppColors.success : cs.error).withAlpha(20),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              'Margin: ${CurrencyFormatter.format(entry.margin!)}',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: entry.margin! >= 0 ? AppColors.success : cs.error,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Dropdown Filter Chips ───────────────────────────────────────────────────

class _VendorFilterChip extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final suppliersAsync = ref.watch(suppliersStreamProvider);
    final selectedVendor = ref.watch(productFlowVendorFilterProvider);
    final suppliers = suppliersAsync.asData?.value ?? [];

    return FilterChip(
      selected: selectedVendor != null,
      avatar: Icon(Icons.storefront_rounded, size: 16, color: selectedVendor != null ? cs.onPrimary : cs.primary),
      label: Text(selectedVendor ?? 'Vendor: All'),
      onSelected: (_) {
        showModalBottomSheet(
          context: context,
          builder: (ctx) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: [
              ListTile(
                title: const Text('All Vendors', style: TextStyle(fontWeight: FontWeight.bold)),
                trailing: selectedVendor == null ? const Icon(Icons.check_rounded) : null,
                onTap: () {
                  ref.read(productFlowVendorFilterProvider.notifier).setVendor(null);
                  Navigator.pop(ctx);
                },
              ),
              const Divider(),
              ...suppliers.map(
                (s) => ListTile(
                  title: Text(s.name),
                  trailing: selectedVendor == s.name ? const Icon(Icons.check_rounded) : null,
                  onTap: () {
                    ref.read(productFlowVendorFilterProvider.notifier).setVendor(s.name);
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CustomerFilterChip extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final selectedCustomer = ref.watch(productFlowCustomerFilterProvider);
    final customersDao = ref.watch(customersDaoProvider);

    return FilterChip(
      selected: selectedCustomer != null,
      avatar: Icon(Icons.person_rounded, size: 16, color: selectedCustomer != null ? cs.onPrimary : cs.primary),
      label: Text(selectedCustomer ?? 'Customer: All'),
      onSelected: (_) async {
        final customers = await customersDao.getAllCustomers();
        if (!context.mounted) return;
        showModalBottomSheet(
          context: context,
          builder: (ctx) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: [
              ListTile(
                title: const Text('All Customers', style: TextStyle(fontWeight: FontWeight.bold)),
                trailing: selectedCustomer == null ? const Icon(Icons.check_rounded) : null,
                onTap: () {
                  ref.read(productFlowCustomerFilterProvider.notifier).setCustomer(null);
                  Navigator.pop(ctx);
                },
              ),
              const Divider(),
              ...customers.map(
                (c) => ListTile(
                  title: Text(c.name),
                  trailing: selectedCustomer == c.name ? const Icon(Icons.check_rounded) : null,
                  onTap: () {
                    ref.read(productFlowCustomerFilterProvider.notifier).setCustomer(c.name);
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ItemFilterChip extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final selectedItem = ref.watch(productFlowItemFilterProvider);
    final itemsAsync = ref.watch(itemsStreamProvider);
    final items = itemsAsync.asData?.value ?? [];

    return FilterChip(
      selected: selectedItem != null,
      avatar: Icon(Icons.inventory_2_rounded, size: 16, color: selectedItem != null ? cs.onPrimary : cs.primary),
      label: Text(selectedItem ?? 'Item: All'),
      onSelected: (_) {
        showModalBottomSheet(
          context: context,
          builder: (ctx) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: [
              ListTile(
                title: const Text('All Items', style: TextStyle(fontWeight: FontWeight.bold)),
                trailing: selectedItem == null ? const Icon(Icons.check_rounded) : null,
                onTap: () {
                  ref.read(productFlowItemFilterProvider.notifier).setItem(null);
                  Navigator.pop(ctx);
                },
              ),
              const Divider(),
              ...items.map(
                (it) => ListTile(
                  title: Text(it.name),
                  subtitle: it.hsnSacCode != null ? Text('HSN: ${it.hsnSacCode}') : null,
                  trailing: selectedItem == it.name ? const Icon(Icons.check_rounded) : null,
                  onTap: () {
                    ref.read(productFlowItemFilterProvider.notifier).setItem(it.name);
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
