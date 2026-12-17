import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/api_client.dart';
import '../core/app_state.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'about_screen.dart';
import 'bank_screen.dart';
import 'barcode_scan_screen.dart';
import 'how_it_works_screen.dart';
import 'province_dashboard_screen.dart';
import 'security_screen.dart';
import 'sources_screen.dart';
import 'support_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with AutomaticKeepAliveClientMixin {
  AppState? _app;
  String _version = '1.0.0';
  bool _uploadingAvatar = false;
  bool _started = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _app = AppScope.read(context);
    _started = true;
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _version = info.buildNumber.isEmpty
            ? info.version
            : '${info.version} (${info.buildNumber})';
      });
    } catch (_) {
      // Keep the fallback version when platform info is unavailable.
    }
  }

  Future<void> _chooseLanguage() async {
    final app = _app;
    if (app == null) return;
    final l = L10n.of(context);
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.t('chooseLanguage'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              _OptionTile(
                leading: _LanguageMark(text: 'ID'),
                title: l.t('indonesian'),
                subtitle: 'Bahasa Indonesia',
                selected: app.language == 'id',
                onTap: () => Navigator.pop(sheetContext, 'id'),
              ),
              const SizedBox(height: 8),
              _OptionTile(
                leading: _LanguageMark(text: 'EN'),
                title: l.t('english'),
                subtitle: 'English',
                selected: app.language == 'en',
                onTap: () => Navigator.pop(sheetContext, 'en'),
              ),
              const SizedBox(height: 12),
              Text(
                l.t('contentLanguageNote'),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected == null || selected == app.language) return;
    await app.changeLanguage(selected);
  }

  Future<void> _chooseTheme() async {
    final app = _app;
    if (app == null) return;
    final l = L10n.of(context);
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.t('chooseTheme'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              _OptionTile(
                leading: const Icon(Icons.light_mode_rounded),
                title: l.t('lightTheme'),
                subtitle: l.t('lightModeDesc'),
                selected: app.themeMode == ThemeMode.light,
                onTap: () => Navigator.pop(sheetContext, 'light'),
              ),
              const SizedBox(height: 8),
              _OptionTile(
                leading: const Icon(Icons.dark_mode_rounded),
                title: l.t('darkTheme'),
                subtitle: l.t('darkModeDesc'),
                selected: app.themeMode == ThemeMode.dark,
                onTap: () => Navigator.pop(sheetContext, 'dark'),
              ),
              const SizedBox(height: 8),
              _OptionTile(
                leading: const Icon(Icons.brightness_auto_rounded),
                title: l.t('defaultTheme'),
                subtitle: l.t('systemMode'),
                selected: app.themeMode == ThemeMode.system,
                onTap: () => Navigator.pop(sheetContext, 'system'),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected == null) return;
    await app.changeTheme(switch (selected) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    });
  }

  Future<void> _editName() async {
    final app = _app;
    if (app == null) return;
    final l = L10n.of(context);
    final controller = TextEditingController(text: app.user?.name ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        String? error;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(l.t('editName')),
            content: TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              maxLength: 40,
              decoration: InputDecoration(
                labelText: l.t('editNameHint'),
                errorText: error,
              ),
              onSubmitted: (value) {
                final trimmed = value.trim();
                if (trimmed.isEmpty) {
                  setDialogState(() => error = l.t('nameRequired'));
                  return;
                }
                Navigator.pop(dialogContext, trimmed);
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(l.t('cancel')),
              ),
              FilledButton(
                onPressed: () {
                  final trimmed = controller.text.trim();
                  if (trimmed.isEmpty) {
                    setDialogState(() => error = l.t('nameRequired'));
                    return;
                  }
                  Navigator.pop(dialogContext, trimmed);
                },
                style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                child: Text(l.t('save')),
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();
    if (result == null || result == app.user?.name) return;
    try {
      await app.updateName(result);
      if (mounted) showAppSnack(context, l.t('nameUpdated'));
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnack(context, friendlyError(context, error), isError: true);
      }
    }
  }

  Future<void> _changeAvatar() async {
    final app = _app;
    if (app == null) return;
    final l = L10n.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.t('photoSource'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              _OptionTile(
                leading: const Icon(Icons.photo_camera_rounded),
                title: l.t('camera'),
                selected: false,
                onTap: () => Navigator.pop(sheetContext, 'camera'),
              ),
              const SizedBox(height: 8),
              _OptionTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: l.t('gallery'),
                selected: false,
                onTap: () => Navigator.pop(sheetContext, 'gallery'),
              ),
              if (app.user?.avatarUrl != null) ...[
                const SizedBox(height: 8),
                _OptionTile(
                  leading: const Icon(Icons.delete_outline_rounded),
                  title: l.t('removePhoto'),
                  selected: false,
                  destructive: true,
                  onTap: () => Navigator.pop(sheetContext, 'remove'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (action == null) return;
    if (action == 'remove') {
      try {
        await app.removeAvatar();
        if (mounted) showAppSnack(context, l.t('removePhoto'));
      } on ApiException catch (error) {
        if (mounted) {
          showAppSnack(context, friendlyError(context, error), isError: true);
        }
      }
      return;
    }
    try {
      final picked = await ImagePicker().pickImage(
        source: action == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 900,
        imageQuality: 86,
      );
      if (picked == null) return;
      final Uint8List bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() => _uploadingAvatar = true);
      await app.uploadAvatar(bytes);
      if (mounted) showAppSnack(context, l.t('avatarUpdated'));
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnack(context, friendlyError(context, error), isError: true);
      }
    } catch (_) {
      if (mounted) {
        showAppSnack(context, l.t('imagePickFailed'), isError: true);
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _showPrivacy() async {
    final l = L10n.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l.t('privacy')),
        content: SingleChildScrollView(child: Text(l.t('privacyText'))),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            child: Text(l.t('close')),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    final app = _app;
    if (app == null) return;
    final l = L10n.of(context);
    final confirmed = await confirmAction(
      context,
      title: l.t('logout'),
      message: l.t('logoutConfirm'),
      confirmLabel: l.t('logout'),
    );
    if (!confirmed) return;
    await app.logout();
  }

  Future<void> _deleteAccount() async {
    final app = _app;
    if (app == null) return;
    final l = L10n.of(context);
    final confirmed = await confirmAction(
      context,
      title: l.t('deleteAccount'),
      message: l.t('deleteAccountConfirm'),
      confirmLabel: l.t('delete'),
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await app.deleteAccount();
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnack(context, friendlyError(context, error), isError: true);
      }
    }
  }

  Future<void> _removeAvatar() async {
    final app = _app;
    if (app == null) return;
    final l = L10n.of(context);
    try {
      await app.removeAvatar();
      if (mounted) showAppSnack(context, l.t('removePhoto'));
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnack(context, friendlyError(context, error), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final app = _app;
    final user = app?.user;
    if (app == null || user == null || !_started) {
      return const SizedBox.shrink();
    }
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 128),
          children: [
            Reveal(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.t('settingsTitle'),
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l.t('settingsSubtitle'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _ProfileCard(
              user: user,
              uploading: _uploadingAvatar,
              onAvatarTap: _changeAvatar,
              onEditName: _editName,
              onRemoveAvatar: user.avatarUrl == null ? null : _removeAvatar,
            ),
            const SizedBox(height: 24),
            Reveal(
              delay: const Duration(milliseconds: 60),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SectionLabel(text: l.t('preferences')),
                  _SettingsGroup(
                    children: [
                      _SettingsTile(
                        icon: Icons.language_rounded,
                        iconColor: const Color(0xFF0E9384),
                        title: l.t('language'),
                        subtitle: app.language == 'en'
                            ? l.t('english')
                            : l.t('indonesian'),
                        onTap: _chooseLanguage,
                      ),
                      _SettingsTile(
                        icon: Icons.palette_rounded,
                        iconColor: AppColors.leaf,
                        title: l.t('theme'),
                        subtitle: switch (app.themeMode) {
                          ThemeMode.light => l.t('lightTheme'),
                          ThemeMode.dark => l.t('darkTheme'),
                          ThemeMode.system => l.t('defaultTheme'),
                        },
                        onTap: _chooseTheme,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Reveal(
              delay: const Duration(milliseconds: 110),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SectionLabel(text: l.t('appSection')),
                  _SettingsGroup(
                    children: [
                      _SettingsTile(
                        icon: Icons.storefront_rounded,
                        iconColor: AppColors.leaf,
                        title: l.t('bankTitle'),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const BankScreen(),
                          ),
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.public_rounded,
                        iconColor: AppColors.leaf,
                        title: l.t('provinceTitle'),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const ProvinceDashboardScreen(),
                          ),
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.qr_code_scanner_rounded,
                        iconColor: AppColors.leaf,
                        title: l.t('barcodeShort'),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const BarcodeScanScreen(),
                          ),
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.route_rounded,
                        iconColor: AppColors.leaf,
                        title: l.t('howItWorks'),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const HowItWorksScreen(),
                          ),
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.info_outline_rounded,
                        iconColor: AppColors.leaf,
                        title: l.t('aboutApp'),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AboutScreen(),
                          ),
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.dataset_rounded,
                        iconColor: const Color(0xFF2F80ED),
                        title: l.t('dataSources'),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SourcesScreen(),
                          ),
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.support_agent_rounded,
                        iconColor: AppColors.leaf,
                        title: l.t('helpContact'),
                        subtitle: l.t('helpContactSubtitle'),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SupportScreen(),
                          ),
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.verified_user_outlined,
                        iconColor: const Color(0xFF0E9384),
                        title: l.t('securityTitle'),
                        subtitle: l.t('securitySubtitle'),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SecurityScreen(),
                          ),
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.shield_outlined,
                        iconColor: const Color(0xFF5C6B61),
                        title: l.t('privacy'),
                        onTap: _showPrivacy,
                      ),
                      _SettingsTile(
                        icon: Icons.numbers_rounded,
                        iconColor: const Color(0xFF5C6B61),
                        title: l.t('appVersion'),
                        subtitle: l.t('appVersionBuild'),
                        trailing: Text(
                          'v$_version',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        showChevron: false,
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            title: Text(l.t('appVersion')),
                            content: Text('EarthGoGreen v$_version'),
                            actions: [
                              FilledButton(
                                onPressed: () => Navigator.pop(dialogContext),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 44),
                                ),
                                child: Text(l.t('close')),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Reveal(
              delay: const Duration(milliseconds: 150),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SectionLabel(text: l.t('account')),
                  _SettingsGroup(
                    children: [
                      _SettingsTile(
                        icon: Icons.logout_rounded,
                        iconColor: const Color(0xFF5C6B61),
                        title: l.t('logout'),
                        onTap: _logout,
                      ),
                      _SettingsTile(
                        icon: Icons.delete_forever_rounded,
                        iconColor: AppColors.danger,
                        title: l.t('deleteAccount'),
                        destructive: true,
                        onTap: _deleteAccount,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Reveal(
              delay: const Duration(milliseconds: 190),
              child: Center(
                child: Column(
                  children: [
                    const AppLogo(size: 34),
                    const SizedBox(height: 8),
                    Text(
                      'EarthGoGreen v$_version',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l.t('madeFor'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant.withValues(
                          alpha: isDark ? 0.8 : 0.75,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.user,
    required this.uploading,
    required this.onAvatarTap,
    required this.onEditName,
    required this.onRemoveAvatar,
  });

  final UserModel user;
  final bool uploading;
  final VoidCallback onAvatarTap;
  final VoidCallback onEditName;
  final VoidCallback? onRemoveAvatar;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(18),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          theme.colorScheme.primary.withValues(alpha: 0.14),
          theme.colorScheme.surface,
        ],
      ),
      border: Border.all(
        color: theme.colorScheme.primary.withValues(alpha: 0.18),
      ),
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: onAvatarTap,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AppAvatar(user: user, size: 70),
                    if (uploading)
                      Positioned.fill(
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.black45,
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: theme.colorScheme.surface,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          Icons.photo_camera_rounded,
                          size: 13,
                          color: theme.colorScheme.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        PointsPill(points: user.pointsBalance, compact: true),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.1,
                            ),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.local_fire_department_rounded,
                                size: 14,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${user.streakDays} ${l.t('streakDays')}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onEditName,
                tooltip: l.t('editName'),
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onAvatarTap,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: Text(l.t('changePhoto')),
                ),
              ),
              if (onRemoveAvatar != null) ...[
                const SizedBox(width: 8),
                IconButton.outlined(
                  onPressed: onRemoveAvatar,
                  tooltip: l.t('removePhoto'),
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var index = 0; index < children.length; index++) ...[
            children[index],
            if (index != children.length - 1)
              Divider(
                height: 1,
                indent: 66,
                color: scheme.outlineVariant.withValues(alpha: 0.35),
              ),
          ],
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.showChevron = true,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = destructive
        ? theme.colorScheme.error
        : theme.colorScheme.onSurface;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 19, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            ?trailing,
            if (showChevron) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.leading,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.destructive = false,
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary.withValues(alpha: 0.09) : scheme.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.4)
                  : scheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: (destructive ? scheme.error : scheme.primary)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: destructive
                    ? Icon(
                        Icons.delete_outline_rounded,
                        color: scheme.error,
                        size: 20,
                      )
                    : DefaultTextStyle(
                        style: const TextStyle(),
                        child: leading,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: destructive ? scheme.error : scheme.onSurface,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? scheme.primary : scheme.outlineVariant,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageMark extends StatelessWidget {
  const _LanguageMark({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}
