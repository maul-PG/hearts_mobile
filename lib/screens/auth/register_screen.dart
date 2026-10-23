import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_ui.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _fullNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _otpController = TextEditingController();
  bool _obscurePassword = true;
  bool _isOtpStep = false;
  bool _isSubmittingOtp = false;
  String _simulatedOtp = '';
  String? _otpError;
  String? _errorMessage;

  @override
  void dispose() {
    _fullNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _submitOtp() async {
    final code = _otpController.text.trim();
    if (code.length != 6) {
      setState(() => _otpError = 'Masukkan 6-digit kode OTP.');
      return;
    }

    setState(() {
      _isSubmittingOtp = true;
      _otpError = null;
    });
    try {
      await context.read<AuthProvider>().register(
        fullName: _fullNameController.text.trim(),
        username: _usernameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        password: _passwordController.text,
        otpCode: code,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmittingOtp = false;
          _otpError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _handleRegister() async {
    final fullName = _fullNameController.text.trim();
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final password = _passwordController.text;

    if (fullName.isEmpty ||
        username.isEmpty ||
        email.isEmpty ||
        phone.isEmpty ||
        password.isEmpty) {
      setState(() {
        _errorMessage = 'Semua field (termasuk nomor HP) wajib diisi.';
      });
      return;
    }

    if (phone.length < 8) {
      setState(() {
        _errorMessage = 'Nomor WhatsApp/HP minimal 8 digit.';
      });
      return;
    }

    if (password.length < 6) {
      setState(() {
        _errorMessage = 'Kata sandi minimal 6 karakter.';
      });
      return;
    }

    setState(() {
      _errorMessage = null;
    });

    try {
      final otpRes = await context.read<AuthProvider>().sendOtp(
        target: phone,
        purpose: 'REGISTER',
      );

      final otpCode = otpRes['otpCode']?.toString() ?? '';

      await NotificationService.showInstantNotification(
        title: 'Verifikasi Hearts Collective',
        body: 'Kode OTP Verifikasi Hearts Collective Anda: $otpCode',
      );

      if (!mounted) return;
      setState(() {
        _simulatedOtp = otpCode;
        _isOtpStep = true;
        _otpController.clear();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<AuthProvider>().isLoading;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Buat Akun Baru')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isOtpStep) ...[
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Kembali ke form pendaftaran',
                      onPressed: _isSubmittingOtp
                          ? null
                          : () => setState(() {
                              _isOtpStep = false;
                              _otpError = null;
                            }),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const Expanded(
                      child: Text(
                        'Verifikasi No. HP',
                        style: TextStyle(
                          fontSize: 22,
                          fontFamily: 'PlayfairDisplay',
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Kode OTP 6 digit dikirim ke ${_phoneController.text.trim()}.',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.secondary,
                  ),
                ),
                if (_simulatedOtp.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.neutral,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Push OTP: $_simulatedOtp',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            _otpController.text = _simulatedOtp;
                          },
                          child: const Text('Tempel OTP'),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                TextField(
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 8,
                    fontFamily: 'monospace',
                  ),
                  decoration: InputDecoration(
                    labelText: 'Kode OTP',
                    hintText: '------',
                    counterText: '',
                    errorText: _otpError,
                    prefixIcon: const Icon(Icons.shield_outlined),
                  ),
                  onChanged: (_) {
                    if (_otpError != null) setState(() => _otpError = null);
                  },
                ),
                const SizedBox(height: 16),
                PressableScale(
                  onTap: _isSubmittingOtp ? null : _submitOtp,
                  child: ElevatedButton(
                    onPressed: _isSubmittingOtp ? null : _submitOtp,
                    child: _isSubmittingOtp
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.neutral,
                            ),
                          )
                        : const Text('Verifikasi'),
                  ),
                ),
              ] else ...[
                const Text(
                  'Bergabung dengan Hearts Collective',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w400,
                    fontFamily: 'PlayfairDisplay',
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 20),

                if (_errorMessage != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.neutral,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.tertiary, width: 1),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: AppColors.tertiary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.tertiary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Full Name
                TextField(
                  controller: _fullNameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Lengkap',
                    prefixIcon: Icon(
                      Icons.badge_outlined,
                      size: 20,
                      color: AppColors.secondary,
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Username
                TextField(
                  controller: _usernameController,
                  decoration: const InputDecoration(
                    labelText: 'Username (contoh: archie_vintage)',
                    prefixIcon: Icon(
                      Icons.alternate_email,
                      size: 20,
                      color: AppColors.secondary,
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Phone / WhatsApp (FR-42)
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Nomor WhatsApp / HP (+62)',
                    prefixIcon: Icon(
                      Icons.phone_iphone_outlined,
                      size: 20,
                      color: AppColors.secondary,
                    ),
                    hintText: '0812xxxxxxxx / +62812xxxxxxxx',
                  ),
                ),
                const SizedBox(height: 14),

                // Email
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Alamat Email',
                    prefixIcon: Icon(
                      Icons.email_outlined,
                      size: 20,
                      color: AppColors.secondary,
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Password
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Kata Sandi (min. 6 karakter)',
                    prefixIcon: const Icon(
                      Icons.lock_outline,
                      size: 20,
                      color: AppColors.secondary,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 20,
                        color: AppColors.secondary,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                PressableScale(
                  onTap: isLoading ? null : _handleRegister,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : _handleRegister,
                    child: isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.neutral,
                            ),
                          )
                        : const Text('Daftar Sekarang'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
