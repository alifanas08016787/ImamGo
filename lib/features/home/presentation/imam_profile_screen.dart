import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../../services/auth_service.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../services/firestore_service.dart';
import '../../../services/storage_service.dart';

class ImamProfileScreen extends StatefulWidget {
  const ImamProfileScreen({super.key});

  @override
  State<ImamProfileScreen> createState() => _ImamProfileScreenState();
}

class _ImamProfileScreenState extends State<ImamProfileScreen> {
  bool isEditing = false;
  bool _isLoadingProfile = true;
  bool _isSaving = false;
  bool _isUploadingPdf = false;
  bool _isUploadingRecording = false;
  bool _isUploadingImage = false;
  String selectedFilter = 'Semua';

  String? _certificateUrl;
  String? _recordingUrl;
  String? _profileImageUrl;

  final TextEditingController nameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController locationController = TextEditingController();
  final TextEditingController bioController = TextEditingController();
  final TextEditingController sijilController = TextEditingController();

  late String _backupName,
      _backupEmail,
      _backupPhone,
      _backupLocation,
      _backupBio,
      _backupSijil;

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
        bioController.text = data?['bio'] ?? '';
        sijilController.text = data?['sijil'] ?? '';
        _certificateUrl = data?['certificateUrl'];
        _recordingUrl = data?['recordingUrl'];
        _profileImageUrl = data?['profileImageUrl'];
        _isLoadingProfile = false;
      });
    }
  }

  void _saveBackup() {
    _backupName = nameController.text;
    _backupEmail = emailController.text;
    _backupPhone = phoneController.text;
    _backupLocation = locationController.text;
    _backupBio = bioController.text;
    _backupSijil = sijilController.text;
  }

  void _restoreBackup() {
    nameController.text = _backupName;
    emailController.text = _backupEmail;
    phoneController.text = _backupPhone;
    locationController.text = _backupLocation;
    bioController.text = _backupBio;
    sijilController.text = _backupSijil;
  }

  Future<void> _saveProfile() async {
    setState(() => _isSaving = true);
    try {
      await FirestoreService.updateProfile({
        'name': nameController.text,
        'email': emailController.text, // Include email
        'phone': phoneController.text,
        'location': locationController.text,
        'bio': bioController.text,
        'sijil': sijilController.text,
        'role': 'imam', // Ensure role stays correct
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        setState(() => isEditing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profil berjaya disimpan!'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Ralat: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _launchUrl(String url) async {
    try {
      // Jika pautan Sijil (Sekarang format imej)
      if (url.contains('/sijil/')) {
        showDialog(
          context: context,
          builder: (ctx) => Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(10),
            child: Stack(
              alignment: Alignment.topRight,
              children: [
                InteractiveViewer(
                  child: Image.network(url, fit: BoxFit.contain),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white, size: 30),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
          ),
        );
        return;
      }

      final uri = Uri.parse(url);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tidak dapat membuka pautan')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ralat membuka pautan')),
        );
      }
    }
  }

  Future<void> _uploadPdf() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    setState(() => _isUploadingPdf = true);
    try {
      final platformFile = result.files.first;
      Uint8List? fileBytes = platformFile.bytes;
      if (fileBytes == null && platformFile.path != null) {
        fileBytes = await File(platformFile.path!).readAsBytes();
      }
      if (fileBytes == null) throw Exception('Gagal membaca fail');

      final url = await StorageService.uploadCertificatePdf(fileBytes, platformFile.name);
      if (mounted) {
        setState(() => _certificateUrl = url);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gambar sijil berjaya dimuat naik!'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Ralat upload: $e')));
      }
    } finally {
      if (mounted) setState(() => _isUploadingPdf = false);
    }
  }

  Future<void> _uploadRecording() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp4', 'mp3', 'm4a', 'mov', 'avi'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    setState(() => _isUploadingRecording = true);
    try {
      final platformFile = result.files.first;
      Uint8List? fileBytes = platformFile.bytes;
      if (fileBytes == null && platformFile.path != null) {
        fileBytes = await File(platformFile.path!).readAsBytes();
      }
      if (fileBytes == null) throw Exception('Gagal membaca fail');

      final url = await StorageService.uploadRecording(fileBytes, platformFile.name);
      if (mounted) {
        setState(() => _recordingUrl = url);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Rakaman berjaya dimuat naik!'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Ralat upload: $e')));
      }
    } finally {
      if (mounted) setState(() => _isUploadingRecording = false);
    }
  }

  Future<void> _uploadProfileImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    setState(() => _isUploadingImage = true);
    try {
      final platformFile = result.files.first;
      Uint8List? fileBytes = platformFile.bytes;
      if (fileBytes == null && platformFile.path != null) {
        fileBytes = await File(platformFile.path!).readAsBytes();
      }
      if (fileBytes == null) throw Exception('Gagal membaca fail');

      final url = await StorageService.uploadProfilePicture(fileBytes, platformFile.name);
      if (mounted) {
        setState(() => _profileImageUrl = url);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gambar profil berjaya dimuat naik!'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Ralat upload gambar: $e')));
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  Future<void> _deletePdf() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Padam Sijil?'),
        content: const Text('Adakah anda pasti mahu memadam sijil PDF ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Padam'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(AuthService.uid)
          .update({'certificateUrl': FieldValue.delete()});
      if (mounted) {
        setState(() => _certificateUrl = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sijil berjaya dipadam.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ralat memadam sijil: $e')),
        );
      }
    }
  }

  Future<void> _deleteRecording() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Padam Rakaman?'),
        content: const Text('Adakah anda pasti mahu memadam rakaman ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Padam'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(AuthService.uid)
          .update({'recordingUrl': FieldValue.delete()});
      if (mounted) {
        setState(() => _recordingUrl = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rakaman berjaya dipadam.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ralat memadam rakaman: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    for (final c in [
      nameController,
      emailController,
      phoneController,
      locationController,
      bioController,
      sijilController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingProfile) {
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
          child: Column(
            children: [
              const SizedBox(height: 20),
              if (nameController.text.isEmpty)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: Colors.orange),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Profil anda belum lengkap. Sila klik "Edit" dan isi maklumat anda untuk mula memohon kerja.',
                          style: TextStyle(color: Colors.brown, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 20),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Maklumat Peribadi',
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
                    Center(
                      child: Column(
                        children: [
                          GestureDetector(
                            onTap: isEditing && !_isUploadingImage
                                ? _uploadProfileImage
                                : null,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CircleAvatar(
                                  radius: 50,
                                  backgroundColor: const Color(0xFFE0F2E9),
                                  backgroundImage: _profileImageUrl != null
                                      ? NetworkImage(_profileImageUrl!)
                                      : null,
                                  child: _profileImageUrl == null
                                      ? const Icon(
                                          Icons.person,
                                          size: 50,
                                          color: Color(0xFF059669),
                                        )
                                      : null,
                                ),
                                if (isEditing)
                                  Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF059669),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.camera_alt,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                if (_isUploadingImage)
                                  const CircularProgressIndicator(
                                    color: Color(0xFF059669),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            nameController.text,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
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
                              'Imam',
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
                      isEditing,
                    ),
                    _buildInfoItem(
                      Icons.email_outlined,
                      'Email',
                      emailController,
                      false,
                    ), // email not editable
                    _buildInfoItem(
                      Icons.phone_outlined,
                      'No. Telefon',
                      phoneController,
                      isEditing,
                    ),
                    _buildInfoItem(
                      Icons.location_on_outlined,
                      'Lokasi',
                      locationController,
                      isEditing,
                    ),
                    _buildInfoItem(
                      Icons.card_membership_outlined,
                      'Sijil & Kelayakan',
                      sijilController,
                      isEditing,
                    ),
                    _buildInfoItem(
                      Icons.description_outlined,
                      'Bio',
                      bioController,
                      isEditing,
                      maxLines: 3,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ── Documents & Uploads Card ───────────────────────────
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.all(20),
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
                    // PDF
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Gambar Sijil Kelayakan',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: _isUploadingPdf ? null : _uploadPdf,
                          icon: _isUploadingPdf
                              ? const SizedBox(
                                  height: 14,
                                  width: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF059669),
                                  ),
                                )
                              : const Icon(Icons.upload_file, size: 18),
                          label: const Text('Muat Naik Sijil'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            minimumSize: const Size(120, 40),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_certificateUrl != null)
                      Row(
                        children: [
                          const Icon(
                            Icons.check_circle,
                            color: Color(0xFF059669),
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Sijil dimuat naik',
                              style: TextStyle(
                                color: Colors.green.shade700,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => _launchUrl(_certificateUrl!),
                            icon: const Icon(Icons.visibility, size: 16),
                            label: const Text('Lihat Sijil'),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF059669),
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(80, 30),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          IconButton(
                            onPressed: _deletePdf,
                            icon: const Icon(Icons.delete_outline, size: 20),
                            color: Colors.red,
                            padding: const EdgeInsets.only(left: 8),
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      )
                    else
                      const Text(
                        'Tiada dokumen dimuat naik.',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),

                    const Divider(height: 32),

                    // Video / Audio
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Video atau Rakaman Bacaan',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: _isUploadingRecording
                              ? null
                              : _uploadRecording,
                          icon: _isUploadingRecording
                              ? const SizedBox(
                                  height: 14,
                                  width: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF059669),
                                  ),
                                )
                              : const Icon(Icons.video_library_outlined, size: 18),
                          label: const Text('Muat Naik'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            minimumSize: const Size(100, 40),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_recordingUrl != null)
                      Row(
                        children: [
                          const Icon(
                            Icons.check_circle,
                            color: Color(0xFF059669),
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Rakaman dimuat naik',
                              style: TextStyle(
                                color: Colors.green.shade700,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => _launchUrl(_recordingUrl!),
                            icon: const Icon(Icons.play_circle_outline, size: 16),
                            label: const Text('Tonton'),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF059669),
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(80, 30),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          IconButton(
                            onPressed: _deleteRecording,
                            icon: const Icon(Icons.delete_outline, size: 20),
                            color: Colors.red,
                            padding: const EdgeInsets.only(left: 8),
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      )
                    else
                      const Text(
                        'Tiada rakaman dimuat naik.',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ── Application Status Card ────────────────────────────
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.all(20),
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
                    const Row(
                      children: [
                        Icon(
                          Icons.assignment_outlined,
                          color: Color(0xFF059669),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Status Permohonan Saya',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterTag('Semua', icon: Icons.list),
                          _buildFilterTag('Menunggu', icon: Icons.access_time),
                          _buildFilterTag(
                            'Diterima',
                            icon: Icons.check_circle_outline,
                          ),
                          _buildFilterTag(
                            'Ditolak',
                            icon: Icons.cancel_outlined,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Real-time applications stream
                    StreamBuilder<QuerySnapshot>(
                      stream: FirestoreService.getMyApplications(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final docs = snapshot.data?.docs ?? [];
                        final filtered = docs.where((d) {
                          final data = d.data() as Map<String, dynamic>;
                          final status = data['status'] as String? ?? '';
                          if (selectedFilter == 'Semua') return true;
                          if (selectedFilter == 'Menunggu') {
                            return status == 'pending';
                          }
                          if (selectedFilter == 'Diterima') {
                            return status == 'accepted';
                          }
                          if (selectedFilter == 'Ditolak') {
                            return status == 'rejected';
                          }
                          return true;
                        }).toList();

                        if (filtered.isEmpty) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.all(20),
                              child: Text(
                                'Tiada permohonan dijumpai.',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ),
                          );
                        }

                        return Column(
                          children: filtered.map((doc) {
                            final data = doc.data() as Map<String, dynamic>;
                            return _buildApplicationCard(data);
                          }).toList(),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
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
    TextEditingController controller,
    bool editing, {
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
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
          if (editing)
            TextField(
              controller: controller,
              maxLines: maxLines,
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

  Widget _buildFilterTag(String label, {IconData? icon}) {
    final isSelected = selectedFilter == label;
    return GestureDetector(
      onTap: () => setState(() => selectedFilter = label),
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF1F4F8) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF1F4F8)),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 16,
                color: isSelected ? const Color(0xFF00A669) : Colors.black54,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? const Color(0xFF00A669) : Colors.black54,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildApplicationCard(Map<String, dynamic> data) {
    final status = data['status'] as String? ?? 'pending';
    Color statusColor;
    String statusLabel;
    switch (status) {
      case 'accepted':
        statusColor = const Color(0xFF00A669);
        statusLabel = 'Diterima';
        break;
      case 'rejected':
        statusColor = Colors.red;
        statusLabel = 'Ditolak';
        break;
      default:
        statusColor = const Color(0xFFFFBF00);
        statusLabel = 'Menunggu';
    }

    final appliedAt = data['appliedAt'];
    String dateStr = '';
    if (appliedAt is Timestamp) {
      final d = appliedAt.toDate();
      dateStr = '${d.day}/${d.month}/${d.year}';
    }

    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance
          .collection('jobPosts')
          .doc(data['jobId'] as String?)
          .get(),
      builder: (context, snapshot) {
        final jobData = snapshot.data?.data() as Map<String, dynamic>?;
        final mosqueName = jobData?['mosqueName'] ?? 'Masjid';
        final location = jobData?['location'] ?? '';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.withValues(alpha: 0.15)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      mosqueName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              if (location.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  location,
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ],
              if (dateStr.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Dimohon: $dateStr',
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
