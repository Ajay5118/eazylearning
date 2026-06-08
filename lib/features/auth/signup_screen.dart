import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../core/constants/grade_bands.dart';
import '../../core/providers/providers.dart';
import 'widgets/auth_shell.dart';

/// Collects name, email, school, pin code, and grade after OTP verification.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _schoolCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  String _gradeBand = GradeBands.defaultBand;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = ref.read(authServiceProvider);
      if (!auth.isLoggedIn) {
        context.go('/login');
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _schoolCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final school = _schoolCtrl.text.trim();
    final pin = _pinCtrl.text.trim();

    if (name.isEmpty) {
      setState(() => _error = 'Please enter your name.');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Please enter a valid email.');
      return;
    }
    if (school.isEmpty) {
      setState(() => _error = 'Please enter your school name.');
      return;
    }
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      setState(() => _error = 'Please enter a valid 6-digit pin code.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref.read(authServiceProvider).completeSignup(
            name: name,
            email: email,
            schoolName: school,
            pinCode: pin,
            gradeBand: _gradeBand,
          );
      ref.read(authControllerProvider.notifier).refresh();
      ref.read(settingsProvider.notifier).refreshFromStorage();
      ref.read(progressRefreshProvider.notifier).state++;
      if (!mounted) return;
      context.go('/home');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not create account. Try logging in again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = ref.watch(authServiceProvider).phone;

    return AuthShell(
      title: 'Create your account',
      subtitle: phone != null
          ? 'Almost done! Tell us a bit about you.\n+$phone'
          : 'Almost done! Tell us a bit about you.',
      child: AuthCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Full name',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _schoolCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'School name',
                prefixIcon: Icon(Icons.school_outlined),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _pinCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Pin code',
                prefixIcon: Icon(Icons.pin_drop_outlined),
                counterText: '',
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Your grade',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'We’ll show lessons matched to your grade.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final grade in GradeBands.all)
                  ChoiceChip(
                    label: Text(GradeBands.label(grade)),
                    selected: _gradeBand == grade,
                    onSelected: (_) => setState(() => _gradeBand = grade),
                    selectedColor: AppColors.cardGoldStart,
                    labelStyle: TextStyle(
                      color: _gradeBand == grade ? Colors.black : Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.error, fontSize: 13),
              ),
            ],
            const SizedBox(height: 24),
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
                  : const Text('Get started'),
            ),
          ],
        ),
      ),
      footer: TextButton(
        onPressed: () => context.go('/login'),
        child: const Text('Already have an account? Log in'),
      ),
    );
  }
}
