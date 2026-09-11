// Per-Item Product Flow Detail Screen — Purchased From & Sold To History
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/product_flow_provider.dart';
import '../../utils/currency_formatter.dart';

class ItemProductFlowDetailScreen extends ConsumerWidget {
  final int itemId;
  final String? itemName;

  const ItemProductFlowDetailScreen({
    super.key,
    required this.itemId,
    this.itemName,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final historyAsync = ref.watch(itemFlowHistoryProvider(itemId));
    final dateFormat = DateFormat('dd MMM yyyy');

    return Scaffold(
      appBar: AppBar(
        title: Text(
          itemName != null ? '$itemName — History' : 'Item Traceability History',
        ),
      ),
      body: historyAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Error loading item history: $err'),
          ),
        ),
        data: (history) {
          final item = history.item;
          final title = item?.name ?? itemName ?? 'Item #$itemId';
          final hsn = item?.hsnSacCode;
          final preferredVendor = history.preferredVendorName ?? 'Not Set';
          final lastCost = item?.lastPurchasePrice;
          final defaultSalePrice = item?.defaultPrice;

          double? markupPct;
          if (lastCost != null && lastCost > 0 && defaultSalePrice != null) {
            markupPct = ((defaultSalePrice - lastCost) / lastCost) * 100;
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Internal Banner ──────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: cs.secondaryContainer.withAlpha(120),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: cs.outline.withAlpha(60)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.lock_outline_rounded, size: 18, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'INTERNAL VENDOR TRACEABILITY — Never shared on customer PDFs',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: cs.onSurface.withAlpha(200),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Item Overview Header Card ───────────────────────────────────
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: cs.outline.withAlpha(80)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: cs.primaryContainer.withAlpha(120),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(Icons.inventory_2_rounded, color: cs.primary, size: 28),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: GoogleFonts.inter(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (hsn != null && hsn.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'HSN / SAC: $hsn',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: cs.onSurface.withAlpha(150),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Divider(height: 1),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _OverviewStat(
                              label: 'Preferred Vendor',
                              value: preferredVendor,
                              icon: Icons.local_shipping_outlined,
                            ),
                          ),
                          Expanded(
                            child: _OverviewStat(
                              label: 'Last Purchase Cost',
                              value: lastCost != null
                                  ? CurrencyFormatter.format(lastCost)
                                  : 'Not recorded',
                              icon: Icons.shopping_bag_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _OverviewStat(
                              label: 'Default Sale Price',
                              value: defaultSalePrice != null
                                  ? CurrencyFormatter.format(defaultSalePrice)
                                  : 'N/A',
                              icon: Icons.sell_outlined,
                            ),
                          ),
                          Expanded(
                            child: _OverviewStat(
                              label: 'Markup %',
                              value: markupPct != null
                                  ? '${markupPct.toStringAsFixed(1)}%'
                                  : 'N/A',
                              icon: Icons.trending_up_rounded,
                              valueColor: markupPct != null
                                  ? (markupPct >= 0 ? AppColors.success : cs.error)
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // ── Summary Totals Bar ──────────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: _TotalCard(
                      title: 'Total Purchased',
                      subtitle: '${history.totalPurchasedQty.toStringAsFixed(history.totalPurchasedQty.truncateToDouble() == history.totalPurchasedQty ? 0 : 1)} units',
                      amount: history.totalPurchaseAmount,
                      color: Colors.purple,
                      icon: Icons.arrow_downward_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _TotalCard(
                      title: 'Total Sold',
                      subtitle: '${history.totalSoldQty.toStringAsFixed(history.totalSoldQty.truncateToDouble() == history.totalSoldQty ? 0 : 1)} units',
                      amount: history.totalSaleAmount,
                      color: AppColors.primaryBlue,
                      icon: Icons.arrow_upward_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // ── Section 1: Purchased From ──────────────────────────────────
              Row(
                children: [
                  Icon(Icons.local_shipping_outlined, color: Colors.purple, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'PURCHASED FROM (Vendor History)',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: cs.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (history.purchases.isEmpty)
                _EmptyHistoryCard(
                  message: 'No purchase bills recorded for this item yet.',
                  icon: Icons.shopping_bag_outlined,
                )
              else
                ...history.purchases.map(
                  (p) => Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: cs.outline.withAlpha(60)),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.purple.withAlpha(25),
                        child: const Icon(Icons.storefront_rounded, size: 18, color: Colors.purple),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.vendorName,
                              style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                          ),
                          Text(
                            CurrencyFormatter.format(p.lineTotal),
                            style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                        ],
                      ),
                      subtitle: Row(
                        children: [
                          Text(
                            'Bill: ${p.billNumber} • ${dateFormat.format(p.date)}',
                            style: TextStyle(fontSize: 12, color: cs.onSurface.withAlpha(140)),
                          ),
                          const Spacer(),
                          Text(
                            '${p.quantity} ${p.unit} @ ${CurrencyFormatter.format(p.pricePerUnit)}',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: cs.onSurface.withAlpha(180)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 24),

              // ── Section 2: Sold To ─────────────────────────────────────────
              Row(
                children: [
                  Icon(Icons.person_outline_rounded, color: AppColors.primaryBlue, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'SOLD TO (Customer History)',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: cs.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (history.sales.isEmpty)
                _EmptyHistoryCard(
                  message: 'No sales invoices recorded for this item yet.',
                  icon: Icons.receipt_long_outlined,
                )
              else
                ...history.sales.map(
                  (s) => Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: cs.outline.withAlpha(60)),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor: AppColors.primaryBlue.withAlpha(25),
                        child: const Icon(Icons.person_rounded, size: 18, color: AppColors.primaryBlue),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.customerName,
                              style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                          ),
                          Text(
                            CurrencyFormatter.format(s.lineTotal),
                            style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text(
                                'Invoice: ${s.invoiceNumber} • ${dateFormat.format(s.date)}',
                                style: TextStyle(fontSize: 12, color: cs.onSurface.withAlpha(140)),
                              ),
                              const Spacer(),
                              Text(
                                '${s.quantity} ${s.unit} @ ${CurrencyFormatter.format(s.pricePerUnit)}',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: cs.onSurface.withAlpha(180)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(Icons.local_shipping_outlined, size: 12, color: cs.onSurface.withAlpha(120)),
                              const SizedBox(width: 4),
                              Text(
                                'Sourced from vendor: ${s.vendorName}',
                                style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: cs.onSurface.withAlpha(140)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }
}

// ── Subwidgets ────────────────────────────────────────────────────────────────

class _OverviewStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? valueColor;

  const _OverviewStat({
    required this.label,
    required this.value,
    required this.icon,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 16, color: cs.onSurface.withAlpha(120)),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 11, color: cs.onSurface.withAlpha(140)),
              ),
              Text(
                value,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: valueColor ?? cs.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TotalCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final double amount;
  final Color color;
  final IconData icon;

  const _TotalCard({
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withAlpha(15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withAlpha(40)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Text(
                title,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            CurrencyFormatter.format(amount),
            style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: color),
          ),
          Text(
            subtitle,
            style: TextStyle(fontSize: 11, color: color.withAlpha(180)),
          ),
        ],
      ),
    );
  }
}

class _EmptyHistoryCard extends StatelessWidget {
  final String message;
  final IconData icon;

  const _EmptyHistoryCard({
    required this.message,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withAlpha(80),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 20, color: cs.onSurface.withAlpha(100)),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              message,
              style: TextStyle(fontSize: 13, color: cs.onSurface.withAlpha(140)),
            ),
          ),
        ],
      ),
    );
  }
}
