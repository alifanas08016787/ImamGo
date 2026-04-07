import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../../services/auth_service.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../services/firestore_service.dart';

class AdminProfileScreen extends StatefulWidget {
  const AdminProfileScreen({super.key});

  @override
  State<AdminProfileScreen> createState() => _AdminProfileScreenState();
}

class _AdminProfileScreenState extends State<AdminProfileScreen> {
  bool isEditing = false;
  bool _isLoading = true;
  bool _isSaving = false;

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final locationController = TextEditingController();
  final mosqueController = TextEditingController();
  final postalController = TextEditingController();
  final addressController = TextEditingController();

  late String _backupName,
      _backupPhone,
      _backupLocation,
      _backupMosque,
      _backupPostal,
      _backupAddress;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final data = await FirestoreService.getMyProfile();
    if (mounted) {
      setState(() {
        nameController.text = data?['name'] ?? '';
        // Fallback to Auth email if not in Firestore
        emailController.text =
            data?['email'] ?? AuthService.currentUser?.email ?? '';
        phoneController.text = data?['phone'] ?? '';
        locationController.text = data?['location'] ?? '';
        mosqueController.text = data?['mosqueName'] ?? '';
        postalController.text = data?['postalCode'] ?? '';
        addressController.text = data?['address'] ?? '';
        _isLoading = false;
      });
    }
  }

  void _saveBackup() {
    _backupName = nameController.text;
    _backupPhone = phoneController.text;
    _backupLocation = locationController.text;
    _backupMosque = mosqueController.text;
    _backupPostal = postalController.text;
    _backupAddress = addressController.text;
  }

  void _restoreBackup() {
    nameController.text = _backupName;
    phoneController.text = _backupPhone;
    locationController.text = _backupLocation;
    mosqueController.text = _backupMosque;
    postalController.text = _backupPostal;
    addressController.text = _backupAddress;
  }

  Future<void> _saveProfile() async {
    setState(() => _isSaving = true);
    // Capture messenger before any async gap
    final messenger = ScaffoldMessenger.of(context);
    try {
      await FirestoreService.updateProfile({
        'name': nameController.text,
        'email': emailController.text,
        'phone': phoneController.text,
        'location': locationController.text,
        'mosqueName': mosqueController.text,
        'postalCode': postalController.text,
        'address': addressController.text,
        'role': 'admin',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) setState(() => isEditing = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Profil berjaya disimpan!'),
          backgroundColor: Color(0xFF059669),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Ralat: $e')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    for (final c in [
      nameController,
      emailController,
      phoneController,
      locationController,
      mosqueController,
      postalController,
      addressController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text(
          'Profil Saya',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: () async {
              final router = GoRouter.of(context);
              await AuthService.signOut();
              router.go('/');
            },
            icon: const Icon(Icons.logout, color: Colors.black),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.backgroundGradientStart, AppTheme.backgroundGradientEnd],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: ResponsiveLayout(
          child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header with Edit/Save/Cancel
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Maklumat Admin',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        if (!isEditing)
                          ElevatedButton.icon(
                            onPressed: () {
                              _saveBackup();
                              setState(() => isEditing = true);
                            },
                            icon: const Icon(Icons.edit, size: 16),
                            label: const Text('Sunting Profil'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF059669),
                              minimumSize: const Size(80, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                          )
                        else
                          Row(
                            children: [
                              OutlinedButton(
                                onPressed: () {
                                  _restoreBackup();
                                  setState(() => isEditing = false);
                                },
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  minimumSize: const Size(60, 36),
                                ),
                                child: const Text('Batal'),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                onPressed: _isSaving ? null : _saveProfile,
                                icon: _isSaving
                                    ? const SizedBox(
                                        height: 14,
                                        width: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.save, size: 16),
                                label: const Text('Simpan'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF059669),
                                  minimumSize: const Size(90, 36),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Avatar / Mosque Icon
                    Center(
                      child: Column(
                        children: [
                          const CircleAvatar(
                            radius: 50,
                            backgroundColor: Color(0xFFF1F4F8),
                            child: Icon(
                              Icons.mosque,
                              size: 48,
                              color: Color(0xFF059669),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            mosqueController.text,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF059669),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Admin Masjid',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    _buildInfoItem(
                      Icons.person_outline,
                      'Nama Penuh',
                      nameController,
                    ),
                    _buildInfoItem(
                      Icons.email_outlined,
                      'Email',
                      emailController,
                      readOnly: true,
                    ),
                    _buildInfoItem(
                      Icons.phone_outlined,
                      'No. Telefon',
                      phoneController,
                    ),
                    _buildInfoItem(
                      Icons.mosque,
                      'Nama Masjid',
                      mosqueController,
                    ),
                    _buildInfoItem(
                      Icons.location_on_outlined,
                      'Lokasi',
                      locationController,
                    ),
                    _buildInfoItem(
                      Icons.local_post_office_outlined,
                      'Poskod',
                      postalController,
                      keyboardType: TextInputType.number,
                    ),
                    _buildInfoItem(
                      Icons.home_outlined,
                      'Alamat',
                      addressController,
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildInfoItem(
    IconData icon,
    String label,
    TextEditingController controller, {
    bool readOnly = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    VoidCallback? onMapTap,
  }) {
    final isMapField = onMapTap != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: const Color(0xFF00A669)),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (isEditing && !readOnly)
            TextField(
              controller: controller,
              maxLines: maxLines,
              keyboardType: keyboardType,
              readOnly: isMapField,
              onTap: isMapField ? onMapTap : null,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFFF1F4F8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(left: 26.0),
              child: Text(
                controller.text,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
