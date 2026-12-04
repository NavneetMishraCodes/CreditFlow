import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/sync/sync_controller.dart';
import 'package:credit_flow/sync/sync_entities.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/widgets/glass_card.dart';
import 'package:credit_flow/widgets/pressable.dart';

/// Compact synchronisation state for the dashboard app bar.
///
/// Uses the same frosted pill language as the rest of the chrome so it reads as
/// part of CreditFlow rather than a bolted-on status widget.
class SyncChip extends StatelessWidget {
  const SyncChip({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final sync = context.watch<SyncController>();
    final look = _lookFor(sync, k);

    return Pressable(
      onTap: onTap,
      scale: 0.95,
      child: Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          // Dim the glass by scaling its own alpha: replacing the alpha of a
          // 12%-white token with 0.6 turned the pill into a 60% grey slab, and
          // the hint-coloured label then vanished into it.
          color: k.isDark
              ? k.glassTop.withValues(alpha: k.glassTop.a * 0.6)
              : Colors.white.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: k.glassBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(look.icon, size: 12, color: look.color),
            const SizedBox(width: 5),
            Text(
              look.label,
              style: TextStyle(
                color: look.color,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
              ),
            ),
          ],
        ),
      ),
    );
  }

  _SyncLook _lookFor(SyncController sync, KhataColors k) {
    switch (sync.status) {
      case SyncStatus.signedOut:
        return _SyncLook(
          icon: Icons.lock_outline_rounded,
          label: 'LOCAL',
          // The hint colour measured ~3:1 on the frosted pill in dark mode, and
          // this is the label most users see, so it gets the body tone instead.
          color: k.textSecondary,
        );
      case SyncStatus.syncing:
        return _SyncLook(
          icon: Icons.sync_rounded,
          label: 'SYNCING',
          color: k.accent,
        );
      case SyncStatus.synced:
        return _SyncLook(
          icon: Icons.cloud_done_rounded,
          label: 'SYNCED',
          color: k.brandDeep,
        );
      case SyncStatus.pending:
        return _SyncLook(
          icon: Icons.cloud_upload_outlined,
          label: sync.pendingCount > 0
              ? '${sync.pendingCount} PENDING'
              : 'PENDING',
          color: k.accent,
        );
      case SyncStatus.offline:
        return _SyncLook(
          icon: Icons.cloud_off_rounded,
          label: 'OFFLINE',
          color: k.textSecondary,
        );
      case SyncStatus.failed:
        return _SyncLook(
          icon: Icons.error_outline_rounded,
          label: 'SYNC FAILED',
          color: k.debit,
        );
    }
  }
}

class _SyncLook {
  const _SyncLook({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;
}

/// Details and a manual retry, in the app's frosted sheet style.
class SyncDetailSheet extends StatelessWidget {
  const SyncDetailSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (_) => const SyncDetailSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final sync = context.watch<SyncController>();
    final rows = <(String, String)>[
      ('Status', _statusText(sync.status)),
      (
        'Waiting to upload',
        sync.pendingCount == 1 ? '1 change' : '${sync.pendingCount} changes',
      ),
      (
        'Last successful sync',
        sync.lastSyncedAt == null ? 'Not yet' : _relative(sync.lastSyncedAt!),
      ),
      if (sync.conflictCount > 0)
        ('Conflicts resolved', '${sync.conflictCount} (cloud copy kept)'),
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: GlassCard(
          blur: 22,
          borderRadius: 28,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: k.hairline,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Synchronisation',
                style: TextStyle(
                  color: k.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Every change is saved on this device first, then uploaded to '
                'your account when a connection is available.',
                style: TextStyle(
                  color: k.textSecondary,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          row.$1,
                          style: TextStyle(
                            color: k.textHint,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      Text(
                        row.$2,
                        style: TextStyle(
                          color: k.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              if (sync.lastError != null) ...<Widget>[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: k.debitSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    sync.lastError!,
                    style: TextStyle(
                      color: k.debit,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: sync.isSignedIn && !sync.isBusy
                      ? () => sync.syncNow()
                      : null,
                  icon: sync.isBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.sync_rounded, size: 18),
                  label: Text(sync.isBusy ? 'Syncing…' : 'Sync now'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _statusText(SyncStatus status) {
    switch (status) {
      case SyncStatus.signedOut:
        return 'Device only';
      case SyncStatus.syncing:
        return 'Syncing';
      case SyncStatus.synced:
        return 'Up to date';
      case SyncStatus.pending:
        return 'Pending changes';
      case SyncStatus.offline:
        return 'Offline';
      case SyncStatus.failed:
        return 'Failed — will retry';
    }
  }

  static String _relative(DateTime time) {
    final delta = DateTime.now().difference(time);
    if (delta.inSeconds < 45) return 'Just now';
    if (delta.inMinutes < 60) return '${delta.inMinutes} min ago';
    if (delta.inHours < 24) return '${delta.inHours} h ago';
    return '${delta.inDays} d ago';
  }
}
