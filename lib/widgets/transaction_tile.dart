import 'package:material_ui/material_ui.dart';

import 'package:credit_flow/models/transaction.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/utils/currency_formatter.dart';
import 'package:credit_flow/widgets/glass_card.dart';

/// A glass ledger-entry row.
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    this.onDelete,
    this.onEdit,
  });

  final Transaction transaction;
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final isCredit = transaction.isCredit;
    final color = isCredit ? k.credit : k.debit;
    final tint = isCredit ? k.creditSoft : k.debitSoft;
    final sign = isCredit ? '+' : '−';
    final note = transaction.note;
    final trailingWidth = (onDelete != null ? 36 : 0) + (onEdit != null ? 36 : 0);

    return GlassCard(
      padding: EdgeInsets.fromLTRB(12, 11, trailingWidth == 0 ? 14 : 4, 11),
      borderRadius: 20,
      onTap: onEdit,
      child: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isCredit ? Icons.south_west_rounded : Icons.north_east_rounded,
              size: 17,
              color: color,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  transaction.type.label,
                  style: TextStyle(
                    color: color,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  (note != null && note.isNotEmpty)
                      ? '$note · ${transaction.dateDisplay}'
                      : transaction.dateDisplay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: k.textHint, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$sign${CurrencyFormatter.formatPlain(transaction.amount.abs())}',
            style: TextStyle(
              color: color,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          if (onEdit != null)
            SizedBox(
              width: 36,
              height: 36,
              child: IconButton(
                onPressed: onEdit,
                tooltip: 'Edit entry',
                padding: EdgeInsets.zero,
                iconSize: 16,
                color: k.textHint,
                icon: const Icon(Icons.edit_outlined),
              ),
            ),
          if (onDelete != null)
            SizedBox(
              width: 36,
              height: 36,
              child: IconButton(
                onPressed: onDelete,
                tooltip: 'Delete entry',
                padding: EdgeInsets.zero,
                iconSize: 17,
                color: k.textHint,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ),
        ],
      ),
    );
  }
}
