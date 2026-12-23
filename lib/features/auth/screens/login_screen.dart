import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rexo_marketplace/core/icons/app_icons.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/glass/glass.dart';
import '../../../services/supabase_service.dart';
import '../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignIn() async {
    if (ref.read(authProvider).isLoading || !_formKey.currentState!.validate()) return;

    await ref.read(authProvider.notifier).signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

    if (!mounted) return;

    final authState = ref.read(authProvider);
    if (authState.status == AuthStatus.mfaRequired) {
      context.go(AppRoutes.mfaChallenge);
      return;
    }
    if (!authState.isAuthenticated && authState.errorMessage != null) {
      showGlassSnackBar(
        context,
        message: authState.errorMessage!,
        tone: GlassToastTone.error,
      );
    }
  }

  Future<void> _handleForgotPassword() async {
    final controller =
        TextEditingController(text: _emailController.text.trim());

    final email = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.28),
      builder: (dialogContext) => GlassDialog(
        title: 'Reset password',
        icon: AppIcons.lock,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "Enter your email and we'll send you a reset link.",
              textAlign: TextAlign.center,
              style: AppTextStyles.subheadline.copyWith(
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            AppSpacing.gapLg,
            GlassTextField(
              controller: controller,
              hint: 'Email',
              keyboardType: TextInputType.emailAddress,
              autofocus: true,
              prefixIcon: AppIcons.sms,
            ),
          ],
        ),
        confirmLabel: 'Send link',
        onConfirm: () =>
            Navigator.pop(dialogContext, controller.text.trim()),
        cancelLabel: 'Cancel',
        onCancel: () => Navigator.pop(dialogContext),
      ),
    );

    controller.dispose();
    if (email == null || email.isEmpty) return;

    try {
      await SupabaseService.resetPassword(email);
      if (!mounted) return;
      showGlassSnackBar(
        context,
        message: 'Reset link sent to $email',
        tone: GlassToastTone.success,
      );
    } catch (e) {
      if (!mounted) return;
      showGlassSnackBar(
        context,
        message: 'Could not send reset link.',
        tone: GlassToastTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return GlassScaffold(
      extendBodyBehindAppBar: false,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.xxl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(children: [
                      Image.asset('assets/logo.png', width: 38, height: 38,
                        cacheWidth: 128,
                        errorBuilder: (_, __, ___) => const Icon(Icons.donut_large,
                            size: 32, color: AppColors.primary)),
                      AppSpacing.gapSm,
                      Text('Campster', style: AppTextStyles.title3.copyWith(
                        fontWeight: FontWeight.w800, color: AppColors.textPrimary,
                        letterSpacing: -0.6,
                      )),
                    ]),
                    const SizedBox(height: 36),
                    Align(alignment: Alignment.centerLeft, child: Text(
                      'Welcome back',
                      style: AppTextStyles.largeTitle.copyWith(
                        fontSize: 32, color: AppColors.textPrimary,
                        letterSpacing: -1, fontWeight: FontWeight.w800,
                      ),
                    )),
                    AppSpacing.gapSm,
                    Align(alignment: Alignment.centerLeft, child: Text(
                      'Sign in to manage your campaigns and earnings.',
                      style: AppTextStyles.subheadline.copyWith(
                        color: AppColors.textSecondary, height: 1.4,
                      ),
                    )),
                    AppSpacing.gapXl,

                    GlassTextField(
                      controller: _emailController,
                      hint: 'Email',
                      prefixIcon: AppIcons.sms,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Enter email';
                        if (!v.contains('@')) return 'Invalid email';
                        return null;
                      },
                    ),
                    AppSpacing.gapMd,

                    // obscureText drives GlassTextField's built-in reveal
                    // toggle, so the screen no longer tracks that state.
                    GlassTextField(
                      controller: _passwordController,
                      hint: 'Password',
                      prefixIcon: AppIcons.lock,
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) {
                        if (!authState.isLoading) _handleSignIn();
                      },
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Enter password';
                        if (v.length < 6) return 'Min 6 characters';
                        return null;
                      },
                    ),
                    AppSpacing.gapLg,

                    GlassButton(
                      label: 'Log in',
                      loading: authState.isLoading,
                      onPressed: authState.isLoading ? null : _handleSignIn,
                      size: GlassButtonSize.large,
                    ),
                    AppSpacing.gapSm,

                    GlassButton.ghost(
                      label: 'Forgot password?',
                      onPressed: _handleForgotPassword,
                      size: GlassButtonSize.small,
                    ),
                    AppSpacing.gapMd,

                    GlassButton.glass(
                      label: 'Create an account',
                      icon: AppIcons.user_add,
                      onPressed: () => context.go(AppRoutes.register),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
