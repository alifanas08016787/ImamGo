import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/app_router.dart';
import '../../../services/auth_service.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/role_selector.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  bool isImamSelected = true;
  bool _isLoading = false;
  String? _errorMessage;

  // Shared
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  // Imam only
  final _locationController = TextEditingController();
  final _sijilController = TextEditingController();
  final _bioController = TextEditingController();

  // Admin only
  final _mosqueController = TextEditingController();
  final _areaController = TextEditingController();
  final _postalController = TextEditingController();
  final _addressController = TextEditingController();

  @override
  void dispose() {
    for (final c in [
      _nameController,
      _emailController,
      _phoneController,
      _passwordController,
      _confirmPasswordController,
      _locationController,
      _sijilController,
      _bioController,
      _mosqueController,
      _areaController,
      _postalController,
      _addressController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _register() async {
    if (_nameController.text.isEmpty ||
        _emailController.text.isEmpty ||
        _phoneController.text.isEmpty ||
        _passwordController.text.isEmpty ||
        _confirmPasswordController.text.isEmpty) {
      setState(() => _errorMessage = 'Sila isi semua medan wajib (*).');
      return;
    }
    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() => _errorMessage = 'Kata laluan tidak sepadan.');
      return;
    }
    if (_passwordController.text.length < 6) {
      setState(
        () => _errorMessage = 'Kata laluan mestilah sekurang-kurangnya 6 aksara.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      String role;
      if (isImamSelected) {
        role = await AuthService.registerImam(
          email: _emailController.text,
          password: _passwordController.text,
          name: _nameController.text,
          phone: _phoneController.text,
          location: _locationController.text,
          sijil: _sijilController.text,
          bio: _bioController.text,
        );
      } else {
        if (_mosqueController.text.isEmpty || _areaController.text.isEmpty) {
          setState(() {
            _errorMessage = 'Sila isi Nama Masjid dan Negeri/Kawasan.';
            _isLoading = false;
          });
          return;
        }
        role = await AuthService.registerAdmin(
          email: _emailController.text,
          password: _passwordController.text,
          name: _nameController.text,
          phone: _phoneController.text,
          mosqueName: _mosqueController.text,
          location: _areaController.text,
          postalCode: _postalController.text,
          address: _addressController.text,
        );
      }
      AppRouter.setRole(role);
      if (mounted) context.go('/home');
    } catch (e) {
      setState(() => _errorMessage = _friendlyError(e.toString()));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _friendlyError(String raw) {
    if (raw.contains('AUTH_ERROR')) {
      if (raw.contains('email-already-in-use'))
        return 'E-mel ini sudah didaftarkan.';
      if (raw.contains('weak-password'))
        return 'Kata laluan terlalu lemah (min 6 aksara).';
      if (raw.contains('invalid-email')) return 'Format e-mel tidak sah.';
      if (raw.contains('operation-not-allowed'))
        return 'Log masuk e-mel/kata laluan belum diaktifkan di Firebase.';
      return 'Ralat Auth: ${raw.split('AUTH_ERROR: ').last}';
    }

    if (raw.contains('FIRESTORE_ERROR')) {
      if (raw.contains('permission-denied')) {
        return 'Firestore Permission Denied. Sila pastikan Firestore Rules anda membenarkan penulisan.';
      }
      return 'Ralat Database: Sila pastikan "Firestore Database" sudah di-aktifkan di Firebase Console.\n\nDetail: ${raw.split('FIRESTORE_ERROR: ').last}';
    }

    if (raw.contains('network')) return 'Tiada sambungan internet.';

    // Fallback
    return 'Ralat: ${raw.replaceFirst('FirebaseException: ', '').replaceFirst('[firebase_auth/unknown] ', '')}';
  }

  Widget _buildField(
    String label,
    TextEditingController controller, {
    String? hint,
    bool isPassword = false,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        obscureText: isPassword,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          filled: true,
          fillColor: const Color(0xFFF1F4F8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Kembali',
          style: TextStyle(color: Colors.black, fontSize: 16),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
      ),
      extendBodyBehindAppBar: true,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.backgroundGradientStart, AppTheme.backgroundGradientEnd],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: const BoxDecoration(
                          color: Color(0xFF059669),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.business_center,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Daftar Akaun Baru',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Text(
                        'Pilih jenis akaun anda',
                        style: TextStyle(color: Colors.grey, fontSize: 14),
                      ),
                      const SizedBox(height: 32),
                      RoleSelector(
                        isImamSelected: isImamSelected,
                        onRoleChanged: (value) =>
                            setState(() => isImamSelected = value),
                      ),
                      const SizedBox(height: 24),
                      _buildField(
                        'Nama Penuh *',
                        _nameController,
                        hint: 'Ustaz Ahmad bin Abdullah',
                      ),
                      _buildField(
                        'E-mel *',
                        _emailController,
                        hint: 'ahmad@emel.com',
                        keyboardType: TextInputType.emailAddress,
                      ),
                      _buildField(
                        'No. Telefon *',
                        _phoneController,
                        hint: '+60123456789',
                        keyboardType: TextInputType.phone,
                      ),
                      _buildField(
                        'Kata Laluan *',
                        _passwordController,
                        isPassword: true,
                      ),
                      _buildField(
                        'Pengesahan Kata Laluan *',
                        _confirmPasswordController,
                        isPassword: true,
                      ),
                      if (isImamSelected) ...[
                        _buildField(
                          'Lokasi',
                          _locationController,
                          hint: 'Kuala Lumpur, Selangor',
                        ),
                        _buildField(
                          'Sijil (pisahkan dengan koma)',
                          _sijilController,
                          hint: 'Hafiz Al-Quran, Sijil Tajwid',
                        ),
                        _buildField(
                          'Bio',
                          _bioController,
                          hint: 'Ceritakan tentang pengalaman anda...',
                          maxLines: 3,
                        ),
                      ] else ...[
                        _buildField(
                          'Nama Masjid *',
                          _mosqueController,
                          hint: 'Masjid Al-Ikhlas',
                        ),
                        _buildField(
                          'Negeri/Kawasan *',
                          _areaController,
                          hint: 'Kuala Lumpur, Selangor',
                        ),
                        _buildField(
                          'Poskod',
                          _postalController,
                          hint: '50000',
                          keyboardType: TextInputType.number,
                        ),
                        _buildField(
                          'Alamat Lengkap',
                          _addressController,
                          hint: 'No. 123, Jalan Masjid...',
                        ),
                      ],
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 4),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _isLoading ? null : _register,
                        child: _isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                isImamSelected
                                    ? 'Daftar sebagai Imam'
                                    : 'Daftar sebagai Admin Masjid',
                              ),
                      ),
                      const SizedBox(height: 24),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text('Sudah ada akaun? '),
                          GestureDetector(
                            onTap: () => context.push('/login'),
                            child: const Text(
                              'Log Masuk',
                              style: TextStyle(
                                color: Color(0xFF00A669),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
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
