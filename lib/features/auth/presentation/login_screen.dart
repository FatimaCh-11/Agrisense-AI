import 'dart:ui' show ImageFilter;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/auth_repository.dart';
import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';
import '../../../core/widgets/leafsight_brand_mark.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  bool _isSignUp = false;

  static const _demos = [
    ('demo.farmer', 'farmer@agrisense.demo', 'Farmer'),
    ('demo.expert', 'expert@agrisense.demo', 'Expert'),
    ('demo.admin', 'fnzahid60@gmail.com', 'Admin'),
  ];

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login([String? demoEmail]) async {
    if (_isSignUp && demoEmail == null) {
      await _createAccount();
      return;
    }
    if (demoEmail != null) {
      _email.text = demoEmail;
      _password.text = AppConfig.demoPassword;
    } else if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .signIn(_email.text, _password.text);
      if (mounted) context.go('/home');
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_friendlyError(error)),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
            label: 'common.retry'.tr(), onPressed: () => _login(demoEmail)),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createAccount() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final activeSession = await ref.read(authRepositoryProvider).signUp(
            fullName: _fullName.text,
            email: _email.text,
            password: _password.text,
            languageCode: context.locale.languageCode,
          );
      if (!mounted) return;
      if (activeSession) {
        context.go('/home');
      } else {
        setState(() => _isSignUp = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('auth.email_verification_sent'.tr()),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_friendlyError(error, signingUp: true)),
        behavior: SnackBarBehavior.floating,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendlyError(Object error, {bool signingUp = false}) {
    final message = error.toString();
    if (message.contains('Add SUPABASE')) return 'auth.setup_error'.tr();
    if (message.toLowerCase().contains('invalid login credentials')) {
      return 'auth.invalid_credentials'.tr();
    }
    if (signingUp) return 'auth.signup_error'.tr();
    return 'auth.network_error'.tr();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
            child: Center(
                child: SingleChildScrollView(
                    child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white, width: 1.6)),
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(27),
                  child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                      child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .86),
                              borderRadius: BorderRadius.circular(27)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                LayoutBuilder(builder: (context, constraints) {
                                  final brand = Row(children: [
                                    const LeafSightBrandMark(size: 48),
                                    const SizedBox(width: 12),
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                          const Text('LeafSight',
                                              style: TextStyle(
                                                  fontSize: 19,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppTheme.ink,
                                                  letterSpacing: .15)),
                                          Text('auth.tagline'.tr(),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  color: AppTheme.ink,
                                                  fontWeight: FontWeight.w600)),
                                        ])),
                                  ]);
                                  return Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                          border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: .95),
                                              width: 1.2),
                                          borderRadius:
                                              BorderRadius.circular(20)),
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            brand,
                                            const SizedBox(height: 8),
                                            Align(
                                                alignment: AlignmentDirectional
                                                    .centerEnd,
                                                child: AppBarLocaleActions(
                                                    speechText:
                                                        'read_aloud.login'.tr(),
                                                    wallpaperStyle: true)),
                                          ]));
                                }),
                                const SizedBox(height: 38),
                                Text(
                                    (_isSignUp
                                            ? 'auth.create_account'
                                            : 'auth.welcome')
                                        .tr(),
                                    style: const TextStyle(
                                        fontSize: 30,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.ink)),
                                const SizedBox(height: 8),
                                Text(
                                    (_isSignUp
                                            ? 'auth.signup_subtitle'
                                            : 'auth.subtitle')
                                        .tr(),
                                    style: TextStyle(
                                        color: AppTheme.ink,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 26),
                                Form(
                                    key: _formKey,
                                    child: Column(children: [
                                      if (_isSignUp) ...[
                                        TextFormField(
                                          controller: _fullName,
                                          textCapitalization:
                                              TextCapitalization.words,
                                          autofillHints: const [
                                            AutofillHints.name
                                          ],
                                          decoration: InputDecoration(
                                              labelText: 'auth.full_name'.tr(),
                                              prefixIcon: const Icon(
                                                  Icons.person_outline)),
                                          validator: (value) => value == null ||
                                                  value.trim().isEmpty
                                              ? 'auth.name_required'.tr()
                                              : null,
                                        ),
                                        const SizedBox(height: 14),
                                      ],
                                      TextFormField(
                                          controller: _email,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          autofillHints: const [
                                            AutofillHints.email
                                          ],
                                          decoration: InputDecoration(
                                              labelText: 'auth.email'.tr(),
                                              prefixIcon: const Icon(Icons
                                                  .alternate_email_rounded)),
                                          validator: (v) =>
                                              v == null || !v.contains('@')
                                                  ? 'auth.invalid_email'.tr()
                                                  : null),
                                      const SizedBox(height: 14),
                                      TextFormField(
                                          controller: _password,
                                          obscureText: !_showPassword,
                                          autofillHints: _isSignUp
                                              ? const [
                                                  AutofillHints.newPassword
                                                ]
                                              : const [AutofillHints.password],
                                          decoration: InputDecoration(
                                              labelText: 'auth.password'.tr(),
                                              prefixIcon: const Icon(
                                                  Icons.lock_outline_rounded),
                                              suffixIcon: IconButton(
                                                  onPressed: () => setState(
                                                      () => _showPassword =
                                                          !_showPassword),
                                                  icon: Icon(_showPassword
                                                      ? Icons.visibility_off
                                                      : Icons.visibility))),
                                          validator: (v) =>
                                              v == null || v.length < 6
                                                  ? 'auth.short_password'.tr()
                                                  : null,
                                          onFieldSubmitted: (_) => _login()),
                                      const SizedBox(height: 18),
                                      SizedBox(
                                          width: double.infinity,
                                          height: 54,
                                          child: FilledButton.icon(
                                            onPressed:
                                                _busy ? null : () => _login(),
                                            icon: _busy
                                                ? const SizedBox(
                                                    width: 18,
                                                    height: 18,
                                                    child:
                                                        CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                            color:
                                                                Colors.white))
                                                : const Icon(
                                                    Icons.login_rounded),
                                            label: Text((_isSignUp
                                                    ? 'auth.create_account'
                                                    : 'auth.sign_in')
                                                .tr()),
                                          )),
                                    ])),
                                const SizedBox(height: 8),
                                Center(
                                    child: TextButton(
                                        style: TextButton.styleFrom(
                                            foregroundColor: AppTheme.forest,
                                            textStyle: const TextStyle(
                                                fontWeight: FontWeight.w700)),
                                        onPressed: _busy
                                            ? null
                                            : () => setState(
                                                () => _isSignUp = !_isSignUp),
                                        child: Text((_isSignUp
                                                ? 'auth.have_account'
                                                : 'auth.need_account')
                                            .tr()))),
                                if (!_isSignUp &&
                                    (kDebugMode || AppConfig.demoMode) &&
                                    AppConfig.demoPassword.isNotEmpty) ...[
                                  const SizedBox(height: 28),
                                  Row(children: [
                                    Expanded(
                                        child: Divider(
                                            color: Colors.grey.shade300)),
                                    Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12),
                                        child: Text('auth.demo_prompt'.tr(),
                                            style: TextStyle(
                                                color: AppTheme.ink,
                                                fontWeight: FontWeight.w700))),
                                    Expanded(
                                        child: Divider(
                                            color: Colors.grey.shade300))
                                  ]),
                                  const SizedBox(height: 12),
                                  Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(children: [
                                          const Icon(Icons.science_outlined,
                                              color: AppTheme.darkForest),
                                          const SizedBox(width: 8),
                                          Text('auth.demo_title'.tr(),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: AppTheme.ink,
                                                      letterSpacing: .15))
                                        ]),
                                        const SizedBox(height: 4),
                                        Text('auth.demo_help'.tr(),
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                    color: AppTheme.ink,
                                                    fontWeight:
                                                        FontWeight.w600)),
                                        const SizedBox(height: 12),
                                        // A public reviewer build may use the production
                                        // backend. Never expose a shared full-access admin
                                        // account there; keep it available for local debug only.
                                        for (final item in (kDebugMode
                                            ? _demos
                                            : _demos.where((demo) =>
                                                demo.$3 != 'Admin'))) ...[
                                          SizedBox(
                                              width: double.infinity,
                                              child: OutlinedButton.icon(
                                                style: OutlinedButton.styleFrom(
                                                  backgroundColor: Colors.white,
                                                  foregroundColor:
                                                      AppTheme.darkForest,
                                                ),
                                                onPressed: _busy
                                                    ? null
                                                    : () => _login(item.$2),
                                                icon: Icon(switch (item.$3) {
                                                  'Farmer' =>
                                                    Icons.agriculture_rounded,
                                                  'Expert' => Icons
                                                      .health_and_safety_outlined,
                                                  _ => Icons
                                                      .admin_panel_settings_outlined
                                                }),
                                                label: Text(
                                                    '${item.$1.tr()}  ·  ${item.$2}',
                                                    overflow:
                                                        TextOverflow.ellipsis),
                                              )),
                                        ],
                                        const SizedBox(height: 4),
                                        Text('auth.demo_password'.tr(),
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                    color: AppTheme.ink,
                                                    fontWeight:
                                                        FontWeight.w600)),
                                      ]),
                                ],
                                const SizedBox(height: 18),
                                Center(
                                    child: TextButton.icon(
                                        style: TextButton.styleFrom(
                                            foregroundColor: AppTheme.forest,
                                            textStyle: const TextStyle(
                                                fontWeight: FontWeight.w700)),
                                        onPressed: () => context.go('/welcome'),
                                        icon: const Icon(
                                            Icons.arrow_back_rounded),
                                        label: Text('common.back'.tr()))),
                              ]))))),
        )))),
      );
}
