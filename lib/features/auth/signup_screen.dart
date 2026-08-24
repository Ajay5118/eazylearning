import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_colors.dart';
import '../../core/config/app_config.dart';
import '../../core/constants/grade_bands.dart';
import '../../core/network/api_client.dart';
import '../../core/providers/providers.dart';
import 'widgets/auth_shell.dart';

/// Student registration — JWT API or mock profile after OTP.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _schoolCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  int? _gradeId;
  int? _schoolId;
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  bool get _remote => AppConfig.useRemoteApi;

  @override
  void initState() {
    super.initState();
    _gradeId = GradeBands.apiIdForNumber(int.parse(GradeBands.defaultBand));
    if (!_remote) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final auth = ref.read(authServiceProvider);
        if (!auth.isLoggedIn) context.go('/login');
      });
    }
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _schoolCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final pin = _pinCtrl.text.trim();

    if (_remote) {
      final phone = _phoneCtrl.text.trim();
      final password = _passwordCtrl.text;
      if (phone.length != 10) {
        setState(() => _error = 'Enter a valid 10-digit phone number.');
        return;
      }
      if (password.length < 6) {
        setState(() => _error = 'Password must be at least 6 characters.');
        return;
      }
      if (_gradeId == null) {
        setState(() => _error = 'Please select your grade.');
        return;
      }
    }

    if (name.isEmpty) {
      setState(() => _error = 'Please enter your name.');
      return;
    }
    if (!_remote && (email.isEmpty || !email.contains('@'))) {
      setState(() => _error = 'Please enter a valid email.');
      return;
    }
    if (!_remote && _schoolCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Please enter your school name.');
      return;
    }
    if (!_remote && !RegExp(r'^\d{6}$').hasMatch(pin)) {
      setState(() => _error = 'Please enter a valid 6-digit pin code.');
      return;
    }
    if (!_remote && _gradeId == null) {
      _gradeId = int.tryParse(GradeBands.defaultBand);
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final auth = ref.read(authServiceProvider);
      if (_remote) {
        await auth.registerStudent(
          phone: _phoneCtrl.text,
          password: _passwordCtrl.text,
          fullName: name,
          gradeId: _gradeId!,
          schoolId: _schoolId,
          pincode: pin.isNotEmpty ? pin : null,
          email: email.isNotEmpty ? email : null,
        );
      } else {
        await auth.completeSignup(
          name: name,
          email: email,
          schoolName: _schoolCtrl.text.trim(),
          pinCode: pin,
          gradeBand: (_gradeId ?? int.parse(GradeBands.defaultBand)).toString(),
        );
      }

      ref.read(authControllerProvider.notifier).refresh();
      ref.read(settingsProvider.notifier).refreshFromStorage();
      ref.read(progressRefreshProvider.notifier).state++;
      if (!mounted) return;
      context.go('/home');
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
        _error = 'Could not create account. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = ref.watch(authServiceProvider).phone;
    final schoolsAsync = _remote ? ref.watch(schoolsProvider) : null;
    final gradesAsync = ref.watch(gradesProvider);
    final grades = gradesAsync.value ?? GradeBands.apiFallbackList();
    final enabledGrades = GradeBands.filterEnabledGrades(grades);
    final schools = schoolsAsync?.value ?? const <Map<String, dynamic>>[];

    return AuthShell(
      title: 'Create your account',
      subtitle: _remote
          ? 'Phone, password, name — Class 10 launch.'
          : phone != null
              ? 'Almost done! Tell us a bit about you.\n+$phone'
              : 'Almost done! Tell us a bit about you.',
      child: AuthCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_remote) ...[
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Phone number',
                  prefixIcon: Icon(Icons.phone_outlined),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordCtrl,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Password (min 6 characters)',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Full name',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            if (_remote && schools.isNotEmpty) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                value: _schoolId,
                decoration: const InputDecoration(
                  labelText: 'School (optional)',
                  prefixIcon: Icon(Icons.school_outlined),
                ),
                items: [
                  for (final s in schools)
                    DropdownMenuItem<int>(
                      value: (s['id'] as num).toInt(),
                      child: Text(
                        s['name']?.toString() ?? 'School',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _schoolId = v),
              ),
            ],
            if (!_remote) ...[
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
            ],
            const SizedBox(height: 20),
            Text(
              'Your grade',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
            const SizedBox(height: 12),
            if (gradesAsync.isLoading && enabledGrades.isEmpty)
              const LinearProgressIndicator()
            else if (enabledGrades.length == 1)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.cardGoldStart.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.cardGoldStart.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  enabledGrades.first['display_name']?.toString() ?? 'Class 10',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              )
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final g in enabledGrades)
                    ChoiceChip(
                      label: Text(
                        g['display_name']?.toString() ??
                            'Grade ${g['number']}',
                      ),
                      selected: _gradeId == (g['id'] as num).toInt(),
                      onSelected: (_) => setState(
                        () => _gradeId = (g['id'] as num).toInt(),
                      ),
                      selectedColor: AppColors.cardGoldStart,
                      labelStyle: TextStyle(
                        color: _gradeId == (g['id'] as num).toInt()
                            ? Colors.black
                            : Colors.white,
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
