import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../../services/auth_service.dart';
import '../../../services/firestore_service.dart';
import 'package:url_launcher/url_launcher.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Map<String, dynamic>? _adminProfile;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final data = await FirestoreService.getMyProfile();
    if (mounted) {
      setState(() {
        _adminProfile = data;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _updateApplicationStatus(
    String applicationId,
    String status,
  ) async {
    await FirestoreService.updateApplicationStatus(applicationId, status);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == 'accepted'
                ? 'Permohonan diterima!'
                : 'Permohonan ditolak.',
          ),
          backgroundColor: status == 'accepted'
              ? const Color(0xFF00A669)
              : Colors.red,
        ),
      );
    }
  }

  Future<void> _launchWhatsApp(String phone) async {
    // Basic formatting: remove spaces/dashes, ensure starts with '60'
    String formattedPhone = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (formattedPhone.startsWith('0')) {
      formattedPhone = '60${formattedPhone.substring(1)}';
    } else if (!formattedPhone.startsWith('+60') &&
        !formattedPhone.startsWith('60')) {
      // Just in case they enter something like '123456789'
      formattedPhone = '60$formattedPhone';
    }

    final url = Uri.parse('https://wa.me/$formattedPhone');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak dapat membuka WhatsApp')),
        );
      }
    }
  }

  Future<void> _launchLink(String urlString) async {
    try {
      // Jika pautan Sijil (Sekarang format imej)
      if (urlString.contains('/sijil/')) {
        showDialog(
          context: context,
          builder: (ctx) => Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(10),
            child: Stack(
              alignment: Alignment.topRight,
              children: [
                InteractiveViewer(
                  child: Image.network(urlString, fit: BoxFit.contain),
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

      final url = Uri.parse(urlString);
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tidak dapat membuka pautan ini.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ralat membuka pautan.')),
        );
      }
    }
  }

  void _showCreateJobDialog() {
    if (_adminProfile == null ||
        (_adminProfile?['mosqueName'] ?? '').isEmpty ||
        (_adminProfile?['location'] ?? '').isEmpty) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Profil Tidak Lengkap'),
          content: const Text(
            'Sila lengkapkan profil masjid anda terlebih dahulu sebelum membuat iklan baharu.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                context.push('/admin-profile');
              },
              child: const Text('Lengkapkan Profil'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
      return;
    }

    final date = TextEditingController();
    final payment = TextEditingController();
    final description = TextEditingController();
    final requirements = TextEditingController();

    Future<void> selectDate() async {
      final picked = await showDatePicker(
        context: context,
        initialDate: DateTime.now(),
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: Color(0xFF059669),
                onPrimary: Colors.white,
                onSurface: Colors.black,
              ),
            ),
            child: child!,
          );
        },
      );
      if (picked != null) {
        // Format: Jumaat, 28 Feb 2025 -> Simplified for now: 28/02/2025
        final day = picked.day.toString().padLeft(2, '0');
        final month = picked.month.toString().padLeft(2, '0');
        final year = picked.year;
        date.text = '$day/$month/$year';
      }
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buat Iklan Baharu'),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Masjid: ${_adminProfile!['mosqueName']}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text('Lokasi: ${_adminProfile!['location']}'),
                const Divider(height: 24),
                _dialogField(
                  date,
                  'Tarikh',
                  readOnly: true,
                  onTap: selectDate,
                  suffixIcon: const Icon(Icons.calendar_today, size: 18),
                ),
                _dialogField(payment, 'Bayaran (cth: RM50 – RM150)'),
                _dialogField(description, 'Penerangan', maxLines: 3),
                _dialogField(requirements, 'Keperluan', maxLines: 2),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (date.text.isEmpty || payment.text.isEmpty) return;
              Navigator.pop(ctx);
              final messenger = ScaffoldMessenger.of(context);
              await FirestoreService.createJobPost(
                mosqueName: _adminProfile!['mosqueName'],
                location: _adminProfile!['location'],
                date: date.text,
                payment: payment.text,
                description: description.text,
                requirements: requirements.text,
              );
              messenger.showSnackBar(
                const SnackBar(
                  content: Text('Iklan berjaya dicipta!'),
                  backgroundColor: Color(0xFF059669),
                ),
              );
            },
            child: const Text('Cipta'),
          ),
        ],
      ),
    );
  }

  Widget _dialogField(
    TextEditingController c,
    String label, {
    int maxLines = 1,
    bool readOnly = false,
    VoidCallback? onTap,
    Widget? suffixIcon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        maxLines: maxLines,
        readOnly: readOnly,
        onTap: onTap,
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: suffixIcon,
          filled: true,
          fillColor: const Color(0xFFF1F4F8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text(
          'Papan Pemuka Admin',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _showCreateJobDialog,
            icon: const Icon(Icons.add_box_outlined, color: Color(0xFF00A669)),
            tooltip: 'Buat Iklan Baharu',
          ),
          IconButton(
            onPressed: () async {
              final router = GoRouter.of(context);
              await AuthService.signOut();
              router.go('/');
            },
            icon: const Icon(Icons.logout, color: Colors.black),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF059669),
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF059669),
          tabs: const [
            Tab(text: 'Menunggu'),
            Tab(text: 'Telah Disemak'),
            Tab(text: 'Iklan Saya'),
          ],
        ),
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
          child: TabBarView(
          controller: _tabController,
          children: [
            _buildApplicationsTab('pending'),
            _buildApplicationsTab(null), // accepted or rejected
            _buildJobPostsTab(),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildApplicationsTab(String? statusFilter) {
    // statusFilter: 'pending' => pending tab; null => reviewed (accepted/rejected)

    return StreamBuilder<QuerySnapshot>(
      stream: FirestoreService.getApplicationsForAdmin(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final allDocs = snapshot.data?.docs ?? [];
        final filtered = allDocs.where((d) {
          final data = d.data() as Map<String, dynamic>;
          final s = data['status'] as String? ?? '';
          if (statusFilter == 'pending') return s == 'pending';
          return s == 'accepted' || s == 'rejected';
        }).toList();

        // Sort locally since orderBy was removed from query
        filtered.sort((a, b) {
          final Map<String, dynamic> dataA = a.data() as Map<String, dynamic>;
          final Map<String, dynamic> dataB = b.data() as Map<String, dynamic>;
          final Timestamp? aDate = dataA['appliedAt'] as Timestamp?;
          final Timestamp? bDate = dataB['appliedAt'] as Timestamp?;
          if (aDate == null && bDate == null) return 0;
          if (aDate == null) return -1; // pending writes to top
          if (bDate == null) return 1;
          return bDate.compareTo(aDate); // descending
        });

        if (filtered.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  statusFilter == 'pending'
                      ? Icons.hourglass_empty
                      : Icons.done_all,
                  size: 48,
                  color: Colors.grey.shade300,
                ),
                const SizedBox(height: 12),
                Text(
                  statusFilter == 'pending'
                      ? 'Tiada permohonan menunggu.'
                      : 'Tiada permohonan yang telah disemak.',
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: filtered.length,
          itemBuilder: (context, i) {
            final doc = filtered[i];
            final data = doc.data() as Map<String, dynamic>;
            return _buildApplicantCard(
              doc.id,
              data,
              isPending: statusFilter == 'pending',
            );
          },
        );
      },
    );
  }

  Widget _buildApplicantCard(
    String docId,
    Map<String, dynamic> data, {
    required bool isPending,
  }) {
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

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(
                    0xFF00A669,
                  ).withValues(alpha: 0.1),
                  backgroundImage:
                      (data['imamProfileImage'] as String? ?? '').isNotEmpty
                      ? NetworkImage(data['imamProfileImage'])
                      : null,
                  child: (data['imamProfileImage'] as String? ?? '').isEmpty
                      ? Text(
                          (data['imamName'] as String? ?? 'I').isNotEmpty
                              ? (data['imamName'] as String)[0].toUpperCase()
                              : 'I',
                          style: const TextStyle(
                            color: Color(0xFF059669),
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data['imamName'] ?? '',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        data['imamLocation'] ?? '',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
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
            if ((data['imamBio'] ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                data['imamBio'],
                style: const TextStyle(color: Colors.grey, fontSize: 12),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (dateStr.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Mohon: $dateStr',
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            if (isPending) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () =>
                          _updateApplicationStatus(docId, 'rejected'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                      ),
                      child: const Text('Tolak'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () =>
                          _updateApplicationStatus(docId, 'accepted'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                      ),
                      child: const Text('Terima'),
                    ),
                  ),
                ],
              ),
            ],
            if ((data['certificateUrl'] ?? '').isNotEmpty ||
                (data['recordingUrl'] ?? '').isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  if ((data['certificateUrl'] ?? '').isNotEmpty)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _launchLink(data['certificateUrl']),
                        icon: const Icon(Icons.image_outlined, size: 16),
                        label: const Text(
                          'Sijil',
                          style: TextStyle(fontSize: 12),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF059669),
                          side: const BorderSide(color: Color(0xFF00A669)),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                      ),
                    ),
                  if ((data['certificateUrl'] ?? '').isNotEmpty &&
                      (data['recordingUrl'] ?? '').isNotEmpty)
                    const SizedBox(width: 8),
                  if ((data['recordingUrl'] ?? '').isNotEmpty)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _launchLink(data['recordingUrl']),
                        icon: const Icon(Icons.play_circle_outline, size: 16),
                        label: const Text(
                          'Rakaman',
                          style: TextStyle(fontSize: 12),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF059669),
                          side: const BorderSide(color: Color(0xFF00A669)),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (status == 'accepted' && (data['imamPhone'] ?? '').isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _launchWhatsApp(data['imamPhone']),
                  icon: const Icon(Icons.chat),
                  label: const Text('Hubungi via WhatsApp'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366), // WhatsApp Green
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildJobPostsTab() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirestoreService.getMyJobPostsStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = (snapshot.data?.docs ?? []).toList();

        // Sort locally since orderBy was removed from query
        docs.sort((a, b) {
          final Map<String, dynamic> dataA = a.data() as Map<String, dynamic>;
          final Map<String, dynamic> dataB = b.data() as Map<String, dynamic>;
          final Timestamp? aDate = dataA['postedDate'] as Timestamp?;
          final Timestamp? bDate = dataB['postedDate'] as Timestamp?;
          if (aDate == null && bDate == null) return 0;
          if (aDate == null) return -1; // pending writes to top
          if (bDate == null) return 1;
          return bDate.compareTo(aDate); // descending
        });

        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.work_outline, size: 48, color: Colors.grey.shade300),
                const SizedBox(height: 12),
                const Text(
                  'Tiada iklan lagi.',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: _showCreateJobDialog,
                  child: const Text('Buat Iklan Baharu'),
                ),
              ],
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (ctx, i) {
            final data = docs[i].data() as Map<String, dynamic>;
            final jobId = docs[i].id;
            return _buildAdminJobCard(jobId, data);
          },
        );
      },
    );
  }

  Widget _buildAdminJobCard(String jobId, Map<String, dynamic> data) {
    final postedAt = data['postedDate'];
    String dateStr = data['date'] ?? '';
    String postedStr = '';
    if (postedAt is Timestamp) {
      final d = postedAt.toDate();
      postedStr = '${d.day}/${d.month}/${d.year}';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.mosque, color: Color(0xFF059669), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    data['mosqueName'] ?? '',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                    size: 20,
                  ),
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Padam Iklan?'),
                        content: const Text(
                          'Tindakan ini tidak boleh dibatalkan.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Batal'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                            ),
                            child: const Text('Padam'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await FirestoreService.deleteJobPost(jobId);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (data['location'] != null)
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 14,
                    color: Colors.grey,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    data['location'],
                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ],
              ),
            if (dateStr.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: Colors.grey,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    dateStr,
                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ],
              ),
            ],
            if ((data['payment'] ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.payments_outlined,
                    size: 14,
                    color: Color(0xFF059669),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    data['payment'],
                    style: const TextStyle(
                      color: Color(0xFF059669),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ],
            if (postedStr.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Dicipta: $postedStr',
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],

            // Show application count
            FutureBuilder<QuerySnapshot>(
              future: FirebaseFirestore.instance
                  .collection('applications')
                  .where('jobId', isEqualTo: jobId)
                  .get(),
              builder: (context, snap) {
                final count = snap.data?.docs.length ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F4F8),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$count permohonan diterima',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
