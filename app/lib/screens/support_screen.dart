import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/api_client.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _description = TextEditingController();
  bool _prefilled = false;
  bool _busy = false;
  String? _emailError;
  String? _descriptionError;
  String? _ticketId;
  String _version = '';

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _version = info.version);
    } catch (_) {
      // Versi hanya pelengkap laporan; abaikan bila tidak terbaca.
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefilled) return;
    _prefilled = true;
    final email = AppScope.read(context).user?.email;
    if (email != null && email.isNotEmpty) {
      _email.text = email;
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _description.dispose();
    super.dispose();
  }

  bool _validEmail(String value) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l = L10n.of(context);
    final email = _email.text.trim();
    final description = _description.text.trim();
    setState(() {
      _emailError = _validEmail(email) ? null : l.t('contactEmailInvalid');
      _descriptionError = description.length < 10
          ? l.t('contactDescriptionTooShort')
          : description.length > 4000
          ? l.t('contactDescriptionTooLong')
          : null;
    });
    if (_emailError != null || _descriptionError != null) return;

    setState(() => _busy = true);
    try {
      final result = await AppScope.read(context).api.postJson(
        '/api/v1/support',
        auth: false,
        body: {
          'email': email,
          'description': description,
          'locale': l.languageCode,
          'app_version': _version,
          'platform': Platform.isAndroid
              ? 'android'
              : Platform.isIOS
              ? 'ios'
              : Platform.operatingSystem,
        },
      );
      if (!mounted) return;
      setState(() {
        _ticketId = (result['ticket_id'] ?? '').toString();
        _description.clear();
        _descriptionError = null;
      });
      FocusScope.of(context).unfocus();
    } on ApiException catch (error) {
      if (!mounted) return;
      showAppSnack(
        context,
        error.isNetwork ? l.t('contactNetworkError') : error.message,
        isError: true,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(context, l.t('contactSendFailed'), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final sent = _ticketId != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('contactTitle')),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            SoftCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.support_agent_rounded,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l.t('contactSubtitle'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (sent)
              _SuccessCard(
                ticketId: _ticketId!,
                onAnother: () => setState(() => _ticketId = null),
              )
            else ...[
              Text(
                l.t('email'),
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                enabled: !_busy,
                decoration: InputDecoration(
                  hintText: 'nama@email.com',
                  prefixIcon: const Icon(Icons.mail_outline_rounded, size: 20),
                  errorText: _emailError,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l.t('contactDescriptionLabel'),
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              TextField(
                controller: _description,
                minLines: 6,
                maxLines: 12,
                maxLength: 4000,
                textInputAction: TextInputAction.newline,
                enabled: !_busy,
                decoration: InputDecoration(
                  hintText: l.t('contactDescriptionHint'),
                  alignLabelWithHint: true,
                  errorText: _descriptionError,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l.t('contactPrivacyNote'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    backgroundColor: AppColors.leaf,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : Text(l.t('contactSend')),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SuccessCard extends StatelessWidget {
  const _SuccessCard({required this.ticketId, required this.onAnother});

  final String ticketId;
  final VoidCallback onAnother;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: AppColors.leaf),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.t('contactSuccessTitle'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            l.t('contactSuccessBody'),
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
          if (ticketId.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${l.t('contactTicket')}: $ticketId',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onAnother,
            icon: const Icon(Icons.edit_note_rounded, size: 18),
            label: Text(l.t('contactAnother')),
          ),
        ],
      ),
    );
  }
}
