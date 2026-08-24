import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/providers/providers.dart';
import '../../core/services/auth_service.dart';
import 'widgets/auth_shell.dart';
import 'widgets/google_sign_in_button.dart';

/// Phone + password login (JWT). Mock OTP when USE_REMOTE_API=false.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _secretCtrl = TextEditingController();
  bool _otpSent = false;
  bool _loading = false;
  bool _googleLoading = false;
  bool _obscurePassword = true;
  String? _error;

  bool get _remote => AppConfig.useRemoteApi;

  @override
  void initState() {
    super.initState();
    if (!_remote) {
      _phoneCtrl.text = AuthService.mockPhone;
    }
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _secretCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final ok = await ref.read(authServiceProvider).sendOtp(_phoneCtrl.text);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (ok) {
        _otpSent = true;
      } else {
        _error = 'Enter a valid 10-digit phone number.';
      }
    });
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final auth = ref.read(authServiceProvider);

    try {
      if (_remote) {
        await auth.login(_phoneCtrl.text, _secretCtrl.text);
      } else {
        final ok = await auth.verifyOtp(_phoneCtrl.text, _secretCtrl.text);
        if (!ok) {
          if (!mounted) return;
          setState(() {
            _loading = false;
            _error =
                'Invalid phone or OTP. Use ${AuthService.mockPhone} / ${AuthService.mockOtp}.';
          });
          return;
        }
      }

      ref.read(authControllerProvider.notifier).refresh();

      if (auth.hasProfile) {
        await auth.syncGradeToProgress();
        await auth.syncServerProgress();
        if (AppConfig.useRemoteApi) {
          await ref.read(remoteProgressSyncProvider).flushPendingSteps();
        }
        ref.read(settingsProvider.notifier).refreshFromStorage();
        ref.read(progressRefreshProvider.notifier).state++;
      }

      if (!mounted) return;
      setState(() => _loading = false);

      await _afterAuthSuccess();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not sign in. Check your credentials.';
      });
    }
  }

  Future<void> _afterAuthSuccess() async {
    final auth = ref.read(authServiceProvider);
    ref.read(authControllerProvider.notifier).refresh();

    if (auth.hasProfile) {
      await auth.syncGradeToProgress();
      await auth.syncServerProgress();
      if (AppConfig.useRemoteApi) {
        await ref.read(remoteProgressSyncProvider).flushPendingSteps();
      }
      ref.read(settingsProvider.notifier).refreshFromStorage();
      ref.read(progressRefreshProvider.notifier).state++;
    }

    if (!mounted) return;

    if (auth.hasProfile) {
      context.go('/home');
    } else {
      context.go('/signup');
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _googleLoading = true;
      _error = null;
    });

    try {
      await ref.read(authServiceProvider).loginWithGoogle();
      if (!mounted) return;
      setState(() => _googleLoading = false);
      await _afterAuthSuccess();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _googleLoading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _googleLoading = false;
        _error = 'Google sign-in failed. Try phone login instead.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      title: 'Welcome back',
      subtitle: _remote
          ? 'Sign in with your phone number and password.'
          : 'Sign in with your phone number and OTP.',
      child: AuthCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Phone number',
                hintText: '9876543210',
                prefixIcon: Icon(Icons.phone_rounded),
                counterText: '',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _secretCtrl,
              obscureText: _remote && _obscurePassword,
              keyboardType:
                  _remote ? TextInputType.visiblePassword : TextInputType.number,
              maxLength: _remote ? null : 3,
              inputFormatters: _remote
                  ? null
                  : [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: _remote ? 'Password' : 'OTP (3 digits)',
                hintText: _remote ? '••••••••' : '999',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                counterText: '',
                suffixIcon: _remote
                    ? IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _obscurePassword = !_obscurePassword),
                      )
                    : null,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.error, fontSize: 13),
              ),
            ],
            const SizedBox(height: 20),
            if (!_remote && !_otpSent)
              FilledButton(
                onPressed: _loading ? null : _sendOtp,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.buttonPurpleStart,
                  minimumSize: const Size.fromHeight(52),
                ),
                child: _loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Send OTP'),
              )
            else
              FilledButton(
                onPressed: _loading ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.cardGoldStart,
                  foregroundColor: Colors.black,
                  minimumSize: const Size.fromHeight(52),
                ),
                child: _loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_remote ? 'Sign in' : 'Verify & continue'),
              ),
            if (_remote && AppConfig.isGoogleSignInConfigured) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Divider(
                      color: Colors.white.withValues(alpha: 0.15),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'or',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.45),
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Divider(
                      color: Colors.white.withValues(alpha: 0.15),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              GoogleSignInButton(
                loading: _googleLoading,
                onPressed: (_loading || _googleLoading) ? null : _signInWithGoogle,
              ),
            ],
            if (!_remote && _otpSent) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: _loading
                    ? null
                    : () => setState(() {
                          _otpSent = false;
                          _secretCtrl.clear();
                          _error = null;
                        }),
                child: const Text('Change phone number'),
              ),
            ],
            if (!_remote) ...[
              const SizedBox(height: 8),
              Text(
                'Demo: phone ${AuthService.mockPhone}, OTP ${AuthService.mockOtp}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.45),
                ),
              ),
            ],
          ],
        ),
      ),
      footer: TextButton(
        onPressed: () => context.go('/signup'),
        child: const Text('New here? Create an account'),
      ),
    );
  }
}
