import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/api.dart';
import '../app/app_state.dart';
import '../app/icons.dart';
import '../app/models.dart';
import '../app/theme.dart';
import '../app/widgets.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppGradients.splash),
      child: ClipRect(
        child: Stack(
          children: [
            AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return Transform.rotate(
                  angle: _controller.value * 2 * math.pi,
                  child: FractionallySizedBox(
                    widthFactor: 1.8,
                    heightFactor: 1.8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: SweepGradient(
                          colors: [
                            AppColors.yellow.withValues(alpha: 0.12),
                            AppColors.lavender.withValues(alpha: 0.20),
                            const Color(0xFF4BB5E5).withValues(alpha: 0.16),
                            AppColors.yellow.withValues(alpha: 0.12),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            Positioned(
              left: -100,
              top: -70,
              child: _blob(240, AppColors.yellow.withValues(alpha: 0.22)),
            ),
            Positioned(
              right: -150,
              bottom: 50,
              child: _blob(
                280,
                const Color(0xFFAC8FF3).withValues(alpha: 0.23),
              ),
            ),
            _floating('file', 35, 130, const Color(0xFFFFE45E), -1.5),
            _floating(
              'bookmark',
              null,
              170,
              const Color(0xFFE0D5FF),
              -3.0,
              right: 32,
            ),
            _floating('box', 55, null, const Color(0xFFBDEEDE), 0, bottom: 170),
            _floating(
              'image',
              null,
              null,
              const Color(0xFFFFC7C1),
              -2.4,
              right: 46,
              bottom: 205,
            ),
            _floating(
              'search',
              null,
              72,
              const Color(0xFFBFE2FF),
              -0.7,
              right: 90,
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(42),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x7208255B),
                          blurRadius: 60,
                          offset: Offset(0, 25),
                        ),
                        BoxShadow(color: Color(0x24FFFFFF), spreadRadius: 8),
                      ],
                    ),
                    child: const TLogo(size: 142, radius: 42),
                  ),
                  const SizedBox(height: 20),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        fontSize: 32,
                        letterSpacing: -1.2,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                      children: [
                        TextSpan(text: 'Temu'),
                        TextSpan(
                          text: 'UNAIR',
                          style: TextStyle(color: AppColors.yellow),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Lost today, found together',
                    style: TextStyle(color: Color(0xFFE7EFFF), fontSize: 13),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 80,
              right: 80,
              bottom: 35,
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      height: 4,
                      child: AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) {
                          return LinearProgressIndicator(
                            value: (_controller.value * 2) % 1,
                            backgroundColor: const Color(0x36FFFFFF),
                            valueColor: const AlwaysStoppedAnimation(
                              AppColors.yellow,
                            ),
                            minHeight: 4,
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Menyiapkan ruang temu...',
                    style: TextStyle(fontSize: 12, color: Color(0xFFE8F1FF)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _blob(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size * 0.44),
      ),
    );
  }

  Widget _floating(
    String icon,
    double? left,
    double? top,
    Color color,
    double delay, {
    double? right,
    double? bottom,
  }) {
    return Positioned(
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final phase = (_controller.value + delay.abs() / 8) % 1;
          final dy = math.sin(phase * 2 * math.pi) * 11;
          final angle = math.sin(phase * 2 * math.pi) * 0.14;
          return Transform.translate(
            offset: Offset(0, dy),
            child: Transform.rotate(angle: angle, child: child),
          );
        },
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0x22FFFFFF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0x33FFFFFF)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x31092351),
                blurRadius: 25,
                offset: Offset(0, 10),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: TIcon(icon, size: 22, color: color),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.state});

  final AppState state;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  Role _role = Role.user;
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _show = false;
  bool _remember = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    final id = _idController.text.trim();
    final password = _passwordController.text;
    if (id.length < 6) {
      setState(
        () => _error = _role == Role.admin
            ? 'NIP minimal 6 karakter.'
            : 'NIM/NIP minimal 6 karakter.',
      );
      return;
    }
    if (password.length < 4) {
      setState(() => _error = 'Kata sandi minimal 4 karakter.');
      return;
    }
    setState(() => _loading = true);
    try {
      await widget.state.login(id, password, _role, remember: _remember);
      if (!mounted) return;
      setState(() => _loading = false);
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = err.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _role == Role.admin;
    return Container(
      decoration: const BoxDecoration(gradient: AppGradients.login),
      child: Stack(
        children: [
          Positioned(
            right: -90,
            top: -110,
            child: _circle(220, const Color(0x358B7BD5)),
          ),
          Positioned(
            left: -60,
            top: 25,
            child: _circle(150, const Color(0x2555B7AA)),
          ),
          Positioned(
            right: 50,
            top: 145,
            child: _circle(65, const Color(0x30FFD429)),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 40, 28, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(29),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x2C1A4A9A),
                          blurRadius: 36,
                          offset: Offset(0, 16),
                        ),
                      ],
                    ),
                    child: const TLogo(size: 104, radius: 29),
                  ),
                ),
                const SizedBox(height: 18),
                Column(
                  children: [
                    Text(
                      isAdmin
                          ? 'PORTAL PETUGAS LOST & FOUND'
                          : 'AKSES SIVITAS UNAIR',
                      style: kOverline,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Selamat Datang di Temu UNAIR!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        height: 1.18,
                        letterSpacing: -1.1,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Temukan, laporkan, dan kembalikan barang dengan aman di lingkungan Universitas Airlangga.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.65,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _roleTabs(),
                const SizedBox(height: 4),
                _fieldLabel(isAdmin ? 'NIP Admin' : 'NIM / NIP'),
                const SizedBox(height: 7),
                TextField(
                  controller: _idController,
                  keyboardType: TextInputType.number,
                  decoration: tInputDecoration(
                    hint: isAdmin
                        ? 'Masukkan NIP terdaftar'
                        : 'Contoh: 042211533001',
                    prefix: const Padding(
                      padding: EdgeInsets.only(left: 13, right: 9),
                      child: TIcon('user', size: 20, color: AppColors.blue),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _fieldLabel('Kata sandi'),
                const SizedBox(height: 7),
                TextField(
                  controller: _passwordController,
                  obscureText: !_show,
                  decoration: tInputDecoration(
                    hint: 'Kata sandi Cybercampus',
                    prefix: const Padding(
                      padding: EdgeInsets.only(left: 13, right: 9),
                      child: TIcon('lock', size: 20, color: AppColors.blue),
                    ),
                    suffix: IconButton(
                      onPressed: () => setState(() => _show = !_show),
                      icon: TIcon('eye', size: 20, color: AppColors.muted),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _rememberBox(),
                    const Spacer(),
                    Tap(
                      onTap: () => setState(() {
                        _error = 'Silakan hubungi helpdesk Cybercampus untuk mengatur ulang kata sandi.';
                      }),
                      child: const Text(
                        'Lupa sandi?',
                        style: TextStyle(
                          color: AppColors.blue,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  InlineError(_error!),
                ],
                const SizedBox(height: 18),
                TButton(
                  onTap: _loading ? null : _submit,
                  disabled: _loading,
                  child: _loading
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(width: 9),
                            Text(
                              'Memverifikasi akun...',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        )
                      : const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Masuk',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(width: 9),
                            TIcon('next', size: 18, color: Colors.white),
                          ],
                        ),
                ),
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const TIcon('shield', size: 20, color: AppColors.green),
                    const SizedBox(width: 9),
                    const Expanded(
                      child: Text(
                        'Gunakan NIM/NIP dan kata sandi akun Temu UNAIR yang terdaftar.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _circle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  Widget _fieldLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
    );
  }

  Widget _roleTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE7EEF8),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          Expanded(child: _roleTab('Mahasiswa / Staf', Role.user)),
          Expanded(child: _roleTab('Admin L&F', Role.admin)),
        ],
      ),
    );
  }

  Widget _roleTab(String label, Role role) {
    final active = _role == role;
    return Tap(
      onTap: () => setState(() {
        _role = role;
        _error = null;
      }),
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: active
              ? const LinearGradient(colors: [AppColors.navy, AppColors.blue])
              : null,
          borderRadius: BorderRadius.circular(10),
          boxShadow: active
              ? const [
                  BoxShadow(
                    color: Color(0x1A1D3153),
                    blurRadius: 9,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : AppColors.muted,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _rememberBox() {
    return Tap(
      onTap: () => setState(() => _remember = !_remember),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: _remember ? AppColors.blue : Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: _remember ? AppColors.blue : const Color(0xFFCDD5E1),
              ),
            ),
            alignment: Alignment.center,
            child: _remember
                ? const TIcon('check', size: 14, color: Colors.white)
                : null,
          ),
          const SizedBox(width: 7),
          const Text(
            'Ingat saya',
            style: TextStyle(fontSize: 13, color: AppColors.ink),
          ),
        ],
      ),
    );
  }
}
