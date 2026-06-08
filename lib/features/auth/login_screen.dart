import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../core/providers/providers.dart';
import '../../core/services/auth_service.dart';
import 'widgets/auth_shell.dart';

/// Phone + 3-digit OTP login. Phase 1 mock: 9999999999 / 999.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phoneCtrl = TextEditingController(text: AuthService.mockPhone);
  final _otpCtrl = TextEditingController();
  bool _otpSent = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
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

  Future<void> _verify() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final auth = ref.read(authServiceProvider);
    final ok = await auth.verifyOtp(_phoneCtrl.text, _otpCtrl.text);
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _loading = false;
        _error =
            'Invalid phone or OTP. Use ${AuthService.mockPhone} / ${AuthService.mockOtp}.';
      });
      return;
    }

    ref.read(authControllerProvider.notifier).refresh();

    if (auth.hasProfile) {
      await auth.syncGradeToProgress();
      ref.read(settingsProvider.notifier).refreshFromStorage();
      ref.read(progressRefreshProvider.notifier).state++;
    }

    if (!mounted) return;
    setState(() => _loading = false);

    if (auth.hasProfile) {
      context.go('/home');
    } else {
      context.go('/signup');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      title: 'Welcome back',
      subtitle: 'Sign in with your phone number and OTP.',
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
                hintText: '9999999999',
                prefixIcon: Icon(Icons.phone_rounded),
                counterText: '',
              ),
            ),
            if (_otpSent) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _otpCtrl,
                keyboardType: TextInputType.number,
                maxLength: 3,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'OTP (3 digits)',
                  hintText: '999',
                  prefixIcon: Icon(Icons.lock_outline_rounded),
                  counterText: '',
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.error, fontSize: 13),
              ),
            ],
            const SizedBox(height: 20),
            if (!_otpSent)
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
                onPressed: _loading ? null : _verify,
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
                    : const Text('Verify & continue'),
              ),
            if (_otpSent) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: _loading
                    ? null
                    : () => setState(() {
                          _otpSent = false;
                          _otpCtrl.clear();
                          _error = null;
                        }),
                child: const Text('Change phone number'),
              ),
            ],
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
        ),
      ),
      footer: TextButton(
        onPressed: () => context.go('/signup'),
        child: const Text('New here? Create an account'),
      ),
    );
  }
}
