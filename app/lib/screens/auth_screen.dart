import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/google_auth.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _focus = FocusNode();

  bool _register = false;
  bool _obscure = true;
  bool _busy = false;
  bool _googleBusy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _switchMode() {
    setState(() => _register = !_register);
  }

  Future<void> _submit() async {
    final app = AppScope.read(context);
    final l = L10n.of(context);
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final password = _password.text;
    final name = _name.text.trim();

    if (email.isEmpty || password.isEmpty || (_register && name.isEmpty)) {
      showAppSnack(context, l.t('fillAllFields'), isError: true);
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      showAppSnack(context, l.t('fillAllFields'), isError: true);
      return;
    }
    if (password.length < 8) {
      showAppSnack(context, l.t('passwordMin'), isError: true);
      return;
    }

    setState(() => _busy = true);
    try {
      if (_register) {
        await app.register(name, email, password);
      } else {
        await app.login(email, password);
      }
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnack(context, friendlyError(context, error), isError: true);
      }
    } catch (error) {
      if (mounted) {
        showAppSnack(context, friendlyError(context, error), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showGoogleError(GoogleAuthException error) async {
    final l = L10n.of(context);
    final detail = error.detail?.trim();
    if (detail == null || detail.isEmpty) {
      showAppSnack(context, l.t(error.code), isError: true);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l.t('googleErrorTitle')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.t(error.code)),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(dialogContext)
                      .colorScheme
                      .surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  detail,
                  style: Theme.of(dialogContext).textTheme.bodySmall
                      ?.copyWith(fontFamily: 'monospace', height: 1.35),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l.t('googleErrorHelp'),
                style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                  color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l.t('close')),
          ),
        ],
      ),
    );
  }

  bool get _googleSupported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> _googleSignIn() async {
    final app = AppScope.read(context);
    FocusScope.of(context).unfocus();
    setState(() => _googleBusy = true);
    try {
      final result = await GoogleAuth.signIn();
      if (result == null) return; // user closed the Google sheet
      final prompt = await app.signInWithGoogle(result.idToken);
      if (prompt == null) return; // signed in; root swaps to the shell
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _GoogleSignUpDialog(prompt: prompt),
      );
    } on GoogleAuthException catch (error) {
      if (mounted) await _showGoogleError(error);
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnack(context, friendlyError(context, error), isError: true);
      }
    } catch (error) {
      if (mounted) {
        showAppSnack(context, friendlyError(context, error), isError: true);
      }
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.forest, AppColors.forestDeep],
          ),
        ),
        child: Stack(
          children: [
            const _AuthBackdrop(),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 26, 22, 26),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Reveal(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const AppLogo(size: 54),
                              const SizedBox(height: 22),
                              Text(
                                'EarthGoGreen',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -1,
                                    ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                l.t('tagline'),
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: Colors.white.withValues(
                                        alpha: 0.72,
                                      ),
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 26),
                        Reveal(
                          delay: const Duration(milliseconds: 90),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? scheme.surface.withValues(alpha: 0.96)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(30),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.16),
                                  blurRadius: 40,
                                  offset: const Offset(0, 18),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AnimatedSwitcher(
                                  duration: AppMotion.fast,
                                  switchInCurve: AppMotion.curve,
                                  switchOutCurve: Curves.easeInCubic,
                                  transitionBuilder: (child, animation) {
                                    final slide = Tween<Offset>(
                                      begin: const Offset(0, 0.08),
                                      end: Offset.zero,
                                    ).animate(animation);
                                    return FadeTransition(
                                      opacity: animation,
                                      child: SlideTransition(
                                        position: slide,
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: Column(
                                    key: ValueKey(_register),
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _register
                                            ? l.t('createAccount')
                                            : l.t('welcomeBack'),
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineSmall,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _register
                                            ? l.t('registerSubtitle')
                                            : l.t('loginSubtitle'),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 22),
                                AnimatedSize(
                                  duration: AppMotion.reduced(context)
                                      ? Duration.zero
                                      : AppMotion.normal,
                                  curve: AppMotion.emphasized,
                                  alignment: Alignment.topCenter,
                                  child: _register
                                      ? Column(
                                          children: [
                                            _FieldLabel(text: l.t('name')),
                                            TextField(
                                              controller: _name,
                                              textInputAction:
                                                  TextInputAction.next,
                                              autofillHints: const [
                                                AutofillHints.name,
                                              ],
                                              decoration: InputDecoration(
                                                hintText: l.t('name'),
                                                prefixIcon: const Icon(
                                                  Icons.person_outline_rounded,
                                                  size: 20,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 14),
                                          ],
                                        )
                                      : const SizedBox(width: double.infinity),
                                ),
                                _FieldLabel(text: l.t('email')),
                                TextField(
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [AutofillHints.email],
                                  decoration: InputDecoration(
                                    hintText: 'nama@email.com',
                                    prefixIcon: const Icon(
                                      Icons.mail_outline_rounded,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                _FieldLabel(text: l.t('password')),
                                TextField(
                                  controller: _password,
                                  focusNode: _focus,
                                  obscureText: _obscure,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) => _busy ? null : _submit(),
                                  autofillHints: const [AutofillHints.password],
                                  decoration: InputDecoration(
                                    hintText: '••••••••',
                                    prefixIcon: const Icon(
                                      Icons.lock_outline_rounded,
                                      size: 20,
                                    ),
                                    suffixIcon: IconButton(
                                      onPressed: () =>
                                          setState(() => _obscure = !_obscure),
                                      icon: Icon(
                                        _obscure
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 22),
                                ElevatedButton(
                                  onPressed: _busy || _googleBusy
                                      ? null
                                      : _submit,
                                  child: AnimatedSwitcher(
                                    duration: AppMotion.fast,
                                    child: _busy
                                        ? const SizedBox(
                                            key: ValueKey('busy'),
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.4,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Text(
                                            key: ValueKey(_register),
                                            _register
                                                ? l.t('createAccount')
                                                : l.t('login'),
                                          ),
                                  ),
                                ),
                                if (_googleSupported) ...[
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      const Expanded(child: Divider()),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: Text(
                                          l.t('or'),
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                      const Expanded(child: Divider()),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  OutlinedButton.icon(
                                    onPressed: _busy || _googleBusy
                                        ? null
                                        : _googleSignIn,
                                    icon: _googleBusy
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.2,
                                            ),
                                          )
                                        : Container(
                                            width: 22,
                                            height: 22,
                                            alignment: Alignment.center,
                                            decoration: const BoxDecoration(
                                              color: Colors.white,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Text(
                                              'G',
                                              style: TextStyle(
                                                color: Color(0xFF4285F4),
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                    label: Text(l.t('continueWithGoogle')),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                TextButton(
                                  onPressed: _switchMode,
                                  child: Text(
                                    _register
                                        ? l.t('alreadyHaveAccount')
                                        : l.t('dontHaveAccount'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Reveal(
                          delay: const Duration(milliseconds: 170),
                          child: Center(
                            child: Text(
                              l.t('madeFor'),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.55),
                                  ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleSignUpDialog extends StatefulWidget {
  const _GoogleSignUpDialog({required this.prompt});

  final GoogleSignUpPrompt prompt;

  @override
  State<_GoogleSignUpDialog> createState() => _GoogleSignUpDialogState();
}

class _GoogleSignUpDialogState extends State<_GoogleSignUpDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.prompt.name,
  );
  late final TextEditingController _email = TextEditingController(
    text: widget.prompt.email,
  );
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final app = AppScope.read(context);
    final l = L10n.of(context);
    final name = _name.text.trim();
    final password = _password.text;

    if (name.length < 2 || password.isEmpty || _confirm.text.isEmpty) {
      setState(() => _error = l.t('fillAllFields'));
      return;
    }
    if (password.length < 8) {
      setState(() => _error = l.t('passwordMin'));
      return;
    }
    if (password != _confirm.text) {
      setState(() => _error = l.t('passwordMismatch'));
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await app.completeGoogleSignUp(
        signupToken: widget.prompt.signupToken,
        name: name,
        password: password,
      );
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = friendlyError(context, error));
    } catch (_) {
      if (mounted) setState(() => _error = l.t('googleSignupFailed'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.person_add_alt_1_rounded,
                            color: scheme.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l.t('googleSignupTitle'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l.t('googleSignupSubtitle'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _FieldLabel(text: l.t('name')),
                    TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.name],
                      decoration: InputDecoration(
                        hintText: l.t('name'),
                        prefixIcon: const Icon(
                          Icons.person_outline_rounded,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _FieldLabel(text: l.t('email')),
                    TextField(
                      controller: _email,
                      readOnly: true,
                      enableInteractiveSelection: true,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(
                          Icons.mail_outline_rounded,
                          size: 20,
                        ),
                        suffixIcon: Icon(
                          Icons.verified_rounded,
                          size: 20,
                          color: scheme.primary,
                        ),
                        helperText: l.t('googleEmailVerified'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _FieldLabel(text: l.t('newPassword')),
                    TextField(
                      controller: _password,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: InputDecoration(
                        hintText: '••••••••',
                        prefixIcon: const Icon(
                          Icons.lock_outline_rounded,
                          size: 20,
                        ),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _FieldLabel(text: l.t('retypePassword')),
                    TextField(
                      controller: _confirm,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _busy ? null : _submit(),
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: InputDecoration(
                        hintText: '••••••••',
                        prefixIcon: const Icon(
                          Icons.lock_reset_rounded,
                          size: 20,
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: AppMotion.fast,
                      alignment: Alignment.topCenter,
                      child: _error == null
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: scheme.errorContainer.withValues(
                                    alpha: 0.55,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _error!,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: scheme.onErrorContainer,
                                      ),
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: Text(l.t('cancel')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: scheme.onPrimary,
                              ),
                            )
                          : Text(l.t('finishGoogleSignup')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7, left: 2),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _AuthBackdrop extends StatelessWidget {
  const _AuthBackdrop();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            right: -90,
            top: -70,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          Positioned(
            left: -60,
            top: 180,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 26,
                ),
              ),
            ),
          ),
          Positioned(
            right: 34,
            bottom: 110,
            child: Icon(
              Icons.eco_rounded,
              size: 110,
              color: Colors.white.withValues(alpha: 0.05),
            ),
          ),
        ],
      ),
    );
  }
}
