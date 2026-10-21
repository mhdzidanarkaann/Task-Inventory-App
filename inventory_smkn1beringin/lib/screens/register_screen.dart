import 'package:flutter/material.dart';

import '../models/item_model.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _isPasswordObscured = true;
  bool _isConfirmPasswordObscured = true;
  bool _isLoading = false;
  bool _isReady = false;
  String _selectedRole = 'User';

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    await loadRegisteredUsers();

    if (!mounted) {
      return;
    }

    setState(() {
      _isReady = true;
    });
  }

  Future<void> _handleRegister() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final String cleanUsername =
        UserAccount.normalizeUsername(_usernameController.text);
    final String cleanPassword = _passwordController.text;

    // Username tidak boleh dipakai ulang, termasuk akun yang pernah ditolak.
    // Riwayat akun disimpan lokal agar aturan ini tetap berlaku setelah aplikasi
    // ditutup dan dibuka kembali.
    UserAccount? existingAccount;
    for (final UserAccount user in registeredUsers) {
      if (UserAccount.normalizeUsername(user.username) == cleanUsername) {
        existingAccount = user;
        break;
      }
    }
    if (existingAccount != null) {
      final String message = switch (existingAccount.approvalStatus) {
        'Ditolak' =>
          'Username ini pernah ditolak dan tidak bisa digunakan lagi. Silakan pilih username lain.',
        'Menunggu Konfirmasi' =>
          'Username ini masih menunggu konfirmasi Admin.',
        _ => 'Username sudah terdaftar. Silakan gunakan username lain.',
      };
      _showMessage(message, isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final UserAccount newUser = UserAccount(
      // Field email lama diisi username untuk kompatibilitas struktur versi lama.
      email: cleanUsername,
      username: cleanUsername,
      password: cleanPassword,
      role: _selectedRole,
      approvalStatus: 'Menunggu Konfirmasi',
      isRegistrationRequest: true,
    );

    registeredUsers.add(newUser);
    final bool saved = await saveRegisteredUsers();

    if (!mounted) {
      return;
    }

    if (!saved) {
      registeredUsers.removeWhere(
        (user) =>
            UserAccount.normalizeUsername(user.username) == cleanUsername,
      );
      setState(() {
        _isLoading = false;
      });
      _showMessage(
        'Gagal menyimpan pendaftaran ke penyimpanan perangkat.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isLoading = false;
    });

    _showMessage(
      'Pendaftaran berhasil dikirim. Tunggu konfirmasi Admin sebelum login.',
    );

    await Future.delayed(const Duration(milliseconds: 900));

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: Colors.white,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
          backgroundColor: isError
              ? const Color(0xFFC62828)
              : const Color(0xFF1B5E20),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      appBar: AppBar(
        title: const Text(
          'Buat Akun',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Kembali',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 470),
            child: Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: !_isReady
                    ? const SizedBox(
                        height: 240,
                        child: Center(
                          child: CircularProgressIndicator(),
                        ),
                      )
                    : Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF4EB),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: const Icon(
                                Icons.person_add_alt_1_rounded,
                                color: Color(0xFF1B5E20),
                                size: 32,
                              ),
                            ),
                            const SizedBox(height: 18),
                            const Text(
                              'Registrasi Pengguna',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF18231B),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Buat username dan tunggu persetujuan Admin sebelum login.',
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 24),
                            TextFormField(
                              controller: _usernameController,
                              keyboardType: TextInputType.text,
                              textCapitalization: TextCapitalization.none,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.username],
                              decoration: const InputDecoration(
                                labelText: 'Username',
                                hintText: 'Contoh: siswa01',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                              validator: (value) {
                                final String username = value?.trim() ?? '';
                                if (username.isEmpty) {
                                  return 'Username wajib diisi.';
                                }
                                if (!RegExp(r'^[A-Za-z0-9._-]{3,20}$')
                                    .hasMatch(username)) {
                                  return 'Username 3–20 karakter (huruf, angka, titik, _ atau -).';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _passwordController,
                              obscureText: _isPasswordObscured,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                hintText: 'Minimal 6 karakter',
                                prefixIcon:
                                    const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  tooltip: _isPasswordObscured
                                      ? 'Tampilkan password'
                                      : 'Sembunyikan password',
                                  onPressed: () {
                                    setState(() {
                                      _isPasswordObscured =
                                          !_isPasswordObscured;
                                    });
                                  },
                                  icon: Icon(
                                    _isPasswordObscured
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (value) {
                                final String password = value ?? '';
                                if (password.isEmpty) {
                                  return 'Password wajib diisi.';
                                }
                                if (password.length < 6) {
                                  return 'Password minimal 6 karakter.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _confirmPasswordController,
                              obscureText: _isConfirmPasswordObscured,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) {
                                if (!_isLoading) {
                                  _handleRegister();
                                }
                              },
                              decoration: InputDecoration(
                                labelText: 'Konfirmasi Password',
                                hintText: 'Ulangi password',
                                prefixIcon:
                                    const Icon(Icons.verified_user_outlined),
                                suffixIcon: IconButton(
                                  tooltip: _isConfirmPasswordObscured
                                      ? 'Tampilkan password'
                                      : 'Sembunyikan password',
                                  onPressed: () {
                                    setState(() {
                                      _isConfirmPasswordObscured =
                                          !_isConfirmPasswordObscured;
                                    });
                                  },
                                  icon: Icon(
                                    _isConfirmPasswordObscured
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (value) {
                                final String confirm = value ?? '';
                                if (confirm.isEmpty) {
                                  return 'Konfirmasi password wajib diisi.';
                                }
                                if (confirm != _passwordController.text) {
                                  return 'Konfirmasi password belum sama.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Peran Akun (Role)',
                                  style: TextStyle(
                                    color: Colors.grey.shade700,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  children: [
                                    ChoiceChip(
                                      label: const Text('User'),
                                      selected: _selectedRole == 'User',
                                      showCheckmark: false,
                                      selectedColor: const Color(0xFF1B5E20)
                                          .withValues(alpha: 0.12),
                                      backgroundColor: Colors.white,
                                      side: BorderSide(
                                        color: _selectedRole == 'User'
                                            ? const Color(0xFF1B5E20)
                                            : const Color(0xFFD6DED8),
                                      ),
                                      labelStyle: TextStyle(
                                        color: _selectedRole == 'User'
                                            ? const Color(0xFF1B5E20)
                                            : Colors.grey.shade700,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      onSelected: _isLoading
                                          ? null
                                          : (_) => setState(() {
                                                _selectedRole = 'User';
                                              }),
                                    ),
                                    ChoiceChip(
                                      label: const Text('Admin'),
                                      selected: _selectedRole == 'Admin',
                                      showCheckmark: false,
                                      selectedColor: const Color(0xFFFFF3CD),
                                      backgroundColor: Colors.white,
                                      side: BorderSide(
                                        color: _selectedRole == 'Admin'
                                            ? const Color(0xFF9A6700)
                                            : const Color(0xFFD6DED8),
                                      ),
                                      labelStyle: TextStyle(
                                        color: _selectedRole == 'Admin'
                                            ? const Color(0xFF805600)
                                            : Colors.grey.shade700,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      onSelected: _isLoading
                                          ? null
                                          : (_) => setState(() {
                                                _selectedRole = 'Admin';
                                              }),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  'Semua akun baru tetap menunggu persetujuan Admin bawaan. Admin hasil registrasi tidak dapat menerima atau menolak pendaftaran.',
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 11.5,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 22),
                            SizedBox(
                              height: 52,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _handleRegister,
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 21,
                                        height: 21,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.4,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.person_add_rounded),
                                          SizedBox(width: 8),
                                          Text(
                                            'BUAT AKUN',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAF9),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFE1E7E3),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.info_outline_rounded,
                                    color: Colors.green.shade700,
                                    size: 19,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Setelah mendaftar, akun berstatus Menunggu Konfirmasi. Kamu baru bisa login setelah Admin menerima pendaftaran.',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: Colors.grey.shade700,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
