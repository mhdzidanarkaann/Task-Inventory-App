import 'package:flutter/material.dart';

import '../models/item_model.dart';
import 'admin_dashboard.dart';
import 'register_screen.dart';
import 'user_dashboard.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isPasswordObscured = true;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _prepareLogin();
  }

  Future<void> _prepareLogin() async {
    await loadRegisteredUsers();
    await fetchAccountsFromServer();

    if (!mounted) {
      return;
    }

    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    // Ambil akun terbaru dari server laptop jika terhubung
    await fetchAccountsFromServer();

    await Future.delayed(const Duration(milliseconds: 350));

    if (!mounted) {
      return;
    }

    final String identifier = _identifierController.text.trim().toLowerCase();
    final String password = _passwordController.text;

    // Satu kolom login menerima email atau username.
    // Email cocok dengan alamat lengkap; tanpa tanda @, sistem mencocokkan
    // username. Akun bawaan tetap memakai alias admin1 dan user1, sedangkan
    // akun registrasi memakai username internal dari bagian sebelum @.
    UserAccount? matchedUser;
    for (final UserAccount user in registeredUsers) {
      final bool identifierMatches = identifier.contains('@')
          ? UserAccount.normalizeEmail(user.email) == identifier
          : UserAccount.normalizeUsername(user.username) == identifier;
      if (identifierMatches && user.password == password) {
        matchedUser = user;
        break;
      }
    }

    setState(() {
      _isLoading = false;
    });

    if (matchedUser == null) {
      _showLoginError();
      return;
    }

    if (matchedUser.approvalStatus == 'Menunggu Konfirmasi') {
      _showAccountStatusMessage(
        'Pendaftaran kamu masih menunggu konfirmasi Admin. Coba login kembali setelah disetujui.',
        isPending: true,
      );
      return;
    }

    if (matchedUser.approvalStatus == 'Ditolak') {
      _showAccountStatusMessage(
        'Pendaftaran belum diterima. Silakan hubungi Admin atau ajukan pendaftaran ulang.',
      );
      return;
    }

    final bool isAdmin = matchedUser.role.trim().toLowerCase() == 'admin';
    final Widget destination = isAdmin
        ? AdminDashboard(currentUser: matchedUser)
        : UserDashboardScreen(currentUser: matchedUser);

    if (!mounted) {
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => destination),
    );
  }

  void _showLoginError() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.error_outline_rounded, color: Colors.white),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Username/email atau password salah. Periksa kembali data login.',
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFFC62828),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  void _showAccountStatusMessage(String message, {bool isPending = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                isPending ? Icons.hourglass_top_rounded : Icons.block_rounded,
                color: Colors.white,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(message)),
            ],
          ),
          backgroundColor: isPending
              ? const Color(0xFF9A6700)
              : const Color(0xFFC62828),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  Future<void> _openRegister() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RegisterScreen()),
    );
    if (mounted) {
      await loadRegisteredUsers();
    }
  }

  Widget _buildServerConfigButton() {
    return ElevatedButton.icon(
      onPressed: _showServerConfigDialog,
      icon: const Icon(Icons.wifi_rounded, color: Colors.white, size: 18),
      label: const Text(
        'Server Wi-Fi',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.3),
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      ),
    );
  }

  Future<void> _showServerConfigDialog() async {
    final currentHost = await getServerHost();
    final controller = TextEditingController(text: currentHost);
    bool testing = false;
    String? testResult;
    bool isSuccess = false;

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.wifi_rounded, color: Color(0xFF1B5E20)),
              SizedBox(width: 10),
              Text('Pengaturan Server Wi-Fi', style: TextStyle(fontSize: 18)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Masukkan alamat IP laptop yang menjalankan server (contoh: 192.168.1.15:4545):',
                  style: TextStyle(fontSize: 13, color: Colors.black87),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: controller,
                  decoration: InputDecoration(
                    labelText: 'Alamat Server & Port',
                    hintText: 'Contoh: 192.168.1.15:4545',
                    prefixIcon: const Icon(Icons.dns_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    helperText: 'Laptop (Chrome): 127.0.0.1:4545\nHP: Masukkan IP Wi-Fi laptop',
                  ),
                ),
                if (testing)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                if (testResult != null)
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(top: 12),
                    decoration: BoxDecoration(
                      color: isSuccess ? Colors.green.shade50 : Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSuccess ? Colors.green.shade300 : Colors.red.shade300,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSuccess
                              ? Icons.check_circle_rounded
                              : Icons.error_outline_rounded,
                          color: isSuccess
                              ? Colors.green.shade800
                              : Colors.red.shade800,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            testResult!,
                            style: TextStyle(
                              fontSize: 12,
                              color: isSuccess
                                  ? Colors.green.shade900
                                  : Colors.red.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            OutlinedButton(
              onPressed: testing
                  ? null
                  : () async {
                      setDialogState(() {
                        testing = true;
                        testResult = null;
                      });
                      final error =
                          await testServerConnectionResult(controller.text);
                      setDialogState(() {
                        testing = false;
                        isSuccess = error == null;
                        testResult = isSuccess
                            ? 'Berhasil terhubung ke Server Laptop SMKN 1 Beringin!'
                            : 'Gagal: $error';
                      });
                    },
              child: const Text('Tes Koneksi'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1B5E20),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                await setServerHost(controller.text);
                await fetchAccountsFromServer();
                if (mounted) {
                  setState(() {});
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Alamat server disimpan & disinkronkan!'),
                      backgroundColor: Color(0xFF1B5E20),
                    ),
                  );
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final bool isWide = size.width >= 800;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF092B0E),
              Color(0xFF1B5E20),
              Color(0xFF2E7D32),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -100,
              right: -70,
              child: _buildGlowCircle(220, Colors.white.withValues(alpha: 0.05)),
            ),
            Positioned(
              bottom: -120,
              left: -90,
              child: _buildGlowCircle(250, Colors.amber.withValues(alpha: 0.06)),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isWide ? 36 : 20,
                    vertical: 28,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: isWide
                        ? _buildWideLayout()
                        : _buildMobileLayout(),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 14,
              right: 14,
              child: SafeArea(
                child: _buildServerConfigButton(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlowCircle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }

  Widget _buildWideLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: _buildBrandPanel()),
        const SizedBox(width: 48),
        SizedBox(width: 420, child: _buildLoginCard()),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return Column(
      children: [
        _buildBrandPanel(compact: true),
        const SizedBox(height: 24),
        _buildLoginCard(),
      ],
    );
  }

  Widget _buildBrandPanel({bool compact = false}) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 20,
        vertical: compact ? 0 : 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: compact ? 58 : 72,
                height: compact ? 58 : 72,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                ),
                child: Image.asset(
                  'assets/logosmk.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.school_rounded,
                    color: Colors.white,
                    size: 40,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Text(
                  'SMKN 1 BERINGIN',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 18 : 28),
          Text(
            'Kelola data sekolah\ndengan lebih rapi.',
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 30 : 44,
              height: 1.08,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'TASK & INVENTORY membantu pencatatan inventaris dan tugas agar lebih cepat, terstruktur, dan mudah dipantau.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: compact ? 13 : 16,
              height: 1.55,
            ),
          ),
          if (!compact) ...[
            const SizedBox(height: 26),
            Row(
              children: [
                _buildFeaturePill(Icons.inventory_2_outlined, 'Inventaris'),
                const SizedBox(width: 10),
                _buildFeaturePill(Icons.task_alt_outlined, 'Tugas'),
                const SizedBox(width: 10),
                _buildFeaturePill(Icons.phone_android_rounded, 'Responsif'),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFeaturePill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.amber.shade300, size: 17),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginCard() {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 18,
      shadowColor: Colors.black.withValues(alpha: 0.28),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 70,
                height: 70,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF4EB),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Image.asset(
                  'assets/logosmk.png',
                  width: 58,
                  height: 58,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.school_rounded,
                    color: Color(0xFF1B5E20),
                    size: 38,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Selamat Datang',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF15211A),
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Masuk untuk mengakses sistem sekolah.',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _identifierController,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                decoration: const InputDecoration(
                  labelText: 'Username atau Email',
                  hintText: 'Masukkan username atau email',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Username atau email wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _passwordController,
                obscureText: _isPasswordObscured,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) {
                  if (!_isLoading) {
                    _handleLogin();
                  }
                },
                decoration: InputDecoration(
                  labelText: 'Password',
                  hintText: 'Minimal 6 karakter',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    tooltip: _isPasswordObscured
                        ? 'Tampilkan password'
                        : 'Sembunyikan password',
                    onPressed: () {
                      setState(() {
                        _isPasswordObscured = !_isPasswordObscured;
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
                  final String pwd = value ?? '';
                  if (pwd.isEmpty) {
                    return 'Password wajib diisi.';
                  }
                  if (pwd.length < 6) {
                    return 'Password minimal 6 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 22),
              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleLogin,
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.login_rounded, size: 20),
                            SizedBox(width: 9),
                            Text(
                              'MASUK KE SISTEM',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Divider(color: Colors.grey.shade300),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      'AKSES PENGGUNA',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade500,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Divider(color: Colors.grey.shade300),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: _isLoading ? null : _openRegister,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text('Buat akun baru'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF1B5E20),
                  minimumSize: const Size(0, 44),
                ),
              ),
              const SizedBox(height: 4),
              TextButton.icon(
                onPressed: _showServerConfigDialog,
                icon: const Icon(Icons.wifi_rounded, size: 18),
                label: const Text('Pengaturan Server Wi-Fi'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.grey.shade700,
                  minimumSize: const Size(0, 40),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
