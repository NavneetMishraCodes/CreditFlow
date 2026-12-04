import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/auth/auth_controller.dart';
import 'package:credit_flow/config/supabase_config.dart';
import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/screens/edit_profile_screen.dart';
import 'package:credit_flow/sync/sync_controller.dart';
import 'package:credit_flow/sync/sync_entities.dart';
import 'package:credit_flow/theme/theme_controller.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/widgets/glass_bar.dart';
import 'package:credit_flow/widgets/glass_card.dart';
import 'package:credit_flow/widgets/pressable.dart';
import 'package:credit_flow/widgets/sync_chip.dart';

/// Profile, appearance, synchronisation controls and the account lifecycle.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int? _deviceRows;
  bool _importing = false;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _loadDeviceRows();
  }

  Future<void> _loadDeviceRows() async {
    final count = await context.read<LedgerProvider>().countDeviceRows();
    if (!mounted) return;
    setState(() => _deviceRows = count);
  }

  Future<void> _editProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const EditProfileScreen()),
    );
    if (mounted) setState(() {});
  }

  Future<void> _importDeviceLedger() async {
    final count = _deviceRows ?? 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add device ledger to this account?'),
        content: Text(
          'This device has $count ${count == 1 ? 'party' : 'parties'} recorded '
          'before you signed in. Adding them links them to this account and '
          'uploads them, so they appear on your other devices.\n\n'
          'Nothing is deleted, and the amounts and dates are not changed.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Not now'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Add to account',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _importing = true);
    try {
      final moved = await context.read<LedgerProvider>().adoptDeviceLedger();
      if (!mounted) return;
      context.read<SyncController>().noteLocalChange();
      await _loadDeviceRows();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            moved == 1
                ? '1 party added to your account.'
                : '$moved parties added to your account.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not add device records. $error')),
      );
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _signOut() async {
    final k = KhataColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out of CreditFlow?'),
        content: const Text(
          'Your entries stay backed up in your account and on this device. '
          'Signing in again restores them. Nothing is deleted.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Sign out',
              style: TextStyle(color: k.debit, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await context.read<AuthController>().signOut();
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  Future<void> _deleteAccount() async {
    final k = KhataColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this account?'),
        content: const Text(
          'This erases every party and entry in your account, both in the cloud '
          'and on this device, and signs you out. Other accounts on this device '
          'are not affected.\n\nThis cannot be undone.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep my account'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Delete everything',
              style: TextStyle(color: k.debit, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    final auth = context.read<AuthController>();
    final result = await auth.deleteAccount();
    if (!mounted) return;
    setState(() => _deleting = false);

    final messenger = ScaffoldMessenger.of(context);
    switch (result) {
      case DeleteAccountResult.fullyDeleted:
        Navigator.of(context).maybePop();
        messenger.showSnackBar(
          const SnackBar(content: Text('Account deleted.')),
        );
      case DeleteAccountResult.dataDeleted:
        Navigator.of(context).maybePop();
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Your ledger data was deleted. The sign-in identity could not be '
              'removed from this device alone — deploy delete_my_account() or '
              'remove the user in the Supabase dashboard.',
            ),
          ),
        );
      case DeleteAccountResult.failed:
        messenger.showSnackBar(
          SnackBar(
            content: Text(auth.error ?? 'Could not delete the account.'),
          ),
        );
      case DeleteAccountResult.notSignedIn:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final auth = context.watch<AuthController>();
    final sync = context.watch<SyncController>();
    final theme = context.watch<ThemeController>();
    final profile = auth.profile;
    final deviceRows = _deviceRows ?? 0;
    final busy = auth.isBusy || _deleting;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: const GlassAppBar(title: Text('Account')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, glassAppBarInset(context) + 8, 20, 32),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: <Widget>[
          GlassCard(
            blur: 12,
            borderRadius: 26,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Row(
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: k.brandFill,
                    borderRadius: BorderRadius.circular(19),
                  ),
                  child: Text(
                    profile?.initial ?? '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        profile?.displayName ?? 'CreditFlow user',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: k.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      if (auth.email != null) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          auth.email!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: k.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit profile',
                  onPressed: busy ? null : _editProfile,
                  icon: const Icon(Icons.edit_outlined, size: 19),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _DetailCard(
            rows: <(String, String?)>[
              ('Business', profile?.businessName),
              ('Phone', profile?.phone),
              if (profile != null)
                ('Member since', _shortDate(profile.createdAt)),
            ],
          ),
          const SizedBox(height: 14),
          _SectionLabel(text: 'APPEARANCE'),
          const SizedBox(height: 8),
          GlassCard(
            borderRadius: 22,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Theme',
                  style: TextStyle(
                    color: k.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Applies to every screen. “System” follows your device '
                  'setting.',
                  style: TextStyle(
                    color: k.textSecondary,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    for (final mode in <ThemeMode>[
                      ThemeMode.system,
                      ThemeMode.light,
                      ThemeMode.dark,
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _ThemeChip(
                            label: _themeLabel(mode),
                            icon: _themeIcon(mode),
                            selected: theme.mode == mode,
                            onTap: () => theme.setMode(mode),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SectionLabel(text: 'CLOUD BACKUP'),
          const SizedBox(height: 8),
          GlassCard(
            borderRadius: 22,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Cloud backup',
                        style: TextStyle(
                          color: k.textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    SyncChip(onTap: () => SyncDetailSheet.show(context)),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  _syncSentence(sync),
                  style: TextStyle(
                    color: k.textSecondary,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
                if (sync.lastError != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    sync.lastError!,
                    style: TextStyle(
                      color: k.debit,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: !sync.isBusy ? () => sync.syncNow() : null,
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: Text(sync.isBusy ? 'Syncing…' : 'Sync now'),
                  ),
                ),
              ],
            ),
          ),
          if (deviceRows > 0) ...<Widget>[
            const SizedBox(height: 14),
            GlassCard(
              borderRadius: 22,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Records from this device',
                    style: TextStyle(
                      color: k.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'This device still holds $deviceRows '
                    '${deviceRows == 1 ? 'party' : 'parties'} recorded before you '
                    'signed in. They are kept separate until you choose to add '
                    'them to this account.',
                    style: TextStyle(
                      color: k.textSecondary,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _importing ? null : _importDeviceLedger,
                      icon: _importing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.library_add_rounded, size: 18),
                      label: Text(
                        _importing ? 'Adding…' : 'Add to this account',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          _SectionLabel(text: 'ABOUT'),
          const SizedBox(height: 8),
          _DetailCard(
            rows: <(String, String?)>[
              (
                'Cloud project',
                SupabaseConfig.isConfigured ? 'Connected' : 'Not configured',
              ),
              ('Sign-in method', auth.usesPasswordProvider ? 'Email' : 'Google'),
              ('App version', '1.0.0'),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: busy ? null : _signOut,
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Sign out'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: busy ? null : _deleteAccount,
              icon: const Icon(Icons.delete_forever_rounded, size: 18),
              label: Text(
                _deleting ? 'Deleting…' : 'Delete account and all data',
                style: TextStyle(color: k.debit, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'System';
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
    }
  }

  static IconData _themeIcon(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return Icons.brightness_auto_rounded;
      case ThemeMode.light:
        return Icons.light_mode_rounded;
      case ThemeMode.dark:
        return Icons.dark_mode_rounded;
    }
  }

  static String _syncSentence(SyncController sync) {
    switch (sync.status) {
      case SyncStatus.signedOut:
        return 'Cloud backup is off. Records stay on this device.';
      case SyncStatus.syncing:
        return 'Uploading your latest changes…';
      case SyncStatus.synced:
        return 'Everything is backed up to your account.';
      case SyncStatus.pending:
        return '${sync.pendingCount} '
            '${sync.pendingCount == 1 ? 'change is' : 'changes are'} waiting to '
            'be uploaded.';
      case SyncStatus.offline:
        return 'You are offline. Changes are saved locally and will upload when '
            'the connection returns.';
      case SyncStatus.failed:
        return 'The last upload did not finish. CreditFlow keeps retrying.';
    }
  }

  static String _shortDate(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return '—';
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${parsed.day} ${months[parsed.month - 1]} ${parsed.year}';
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: TextStyle(
          color: k.textHint,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _ThemeChip extends StatelessWidget {
  const _ThemeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? k.creditSoft : k.field,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? k.brandDeep.withValues(alpha: 0.35)
                : k.hairline,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 17, color: selected ? k.brandDeep : k.textHint),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? k.textPrimary : k.textHint,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.rows});

  final List<(String, String?)> rows;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final visible = rows.where((row) => row.$2 != null && row.$2!.isNotEmpty);
    if (visible.isEmpty) return const SizedBox.shrink();

    return GlassCard(
      borderRadius: 22,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        children: <Widget>[
          for (final row in visible)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      row.$1,
                      style: TextStyle(color: k.textHint, fontSize: 12.5),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      row.$2!,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: k.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
