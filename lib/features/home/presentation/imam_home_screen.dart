import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'job_card.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../../services/firestore_service.dart';
import '../../../services/auth_service.dart';
import '../../../shared/theme/app_theme.dart';

class ImamHomeScreen extends StatefulWidget {
  const ImamHomeScreen({super.key});

  @override
  State<ImamHomeScreen> createState() => _ImamHomeScreenState();
}

class _ImamHomeScreenState extends State<ImamHomeScreen> {
  String searchQuery = '';
  String? selectedLocation;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _minPayController = TextEditingController();
  final TextEditingController _maxPayController = TextEditingController();

  // Tracks whether the filter panel is expanded
  bool _showFilter = false;

  // Applied filter values (only updated when "Cari" is pressed)
  String _appliedQuery = '';
  String? _appliedLocation;
  int _appliedMinPay = 0;
  int? _appliedMaxPay;

  void _applyFilters() {
    setState(() {
      _appliedQuery = _searchController.text.trim();
      _appliedLocation = selectedLocation;
      _appliedMinPay = int.tryParse(_minPayController.text.trim()) ?? 0;
      _appliedMaxPay = _maxPayController.text.trim().isEmpty
          ? null
          : int.tryParse(_maxPayController.text.trim());
      _showFilter = false; // collapse the panel after applying
    });
  }

  void _clearFilters() {
    _searchController.clear();
    _minPayController.clear();
    _maxPayController.clear();
    setState(() {
      selectedLocation = null;
      _appliedQuery = '';
      _appliedLocation = null;
      _appliedMinPay = 0;
      _appliedMaxPay = null;
    });
  }

  // Helper function to extract maximum number from a payment string.
  // Example: "RM50 - RM150" yields 150. "RM 50.00" yields 50.
  int _extractMaxPayment(String paymentStr) {
    if (paymentStr.isEmpty) return 0;
    // Extract continuous blocks of digits
    final matches = RegExp(r'\d+').allMatches(paymentStr);
    if (matches.isEmpty) return 0;

    int maxVal = 0;
    for (final m in matches) {
      final val = int.tryParse(m.group(0) ?? '0') ?? 0;
      if (val > maxVal) maxVal = val;
    }
    return maxVal;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _minPayController.dispose();
    _maxPayController.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _imamProfile;
  // Set of jobIds imam has already applied for
  final Set<String> _appliedJobIds = {};

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadMyApplications();
  }

  Future<void> _loadProfile() async {
    final data = await FirestoreService.getMyProfile();
    if (mounted) setState(() => _imamProfile = data);
  }

  Future<void> _loadMyApplications() async {
    FirestoreService.getMyApplications().listen((snapshot) {
      if (mounted) {
        setState(() {
          _appliedJobIds.clear();
          for (final doc in snapshot.docs) {
            final data = doc.data() as Map<String, dynamic>;
            _appliedJobIds.add(data['jobId'] as String? ?? '');
          }
        });
      }
    });
  }

  Future<void> _applyForJob(String jobId) async {
    if (_imamProfile == null) return;
    try {
      await FirestoreService.applyForJob(jobId: jobId, imamData: _imamProfile!);
      if (mounted) {
        setState(() => _appliedJobIds.add(jobId));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Permohonan berjaya dihantar!'),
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
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ImamGo',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF059669),
              ),
            ),
            Text(
              'Selamat datang, ${_imamProfile?['name'] ?? AuthService.currentUser?.email ?? ''}',
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (_imamProfile?['profileImageUrl'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: CircleAvatar(
                radius: 18,
                backgroundImage: NetworkImage(
                  _imamProfile!['profileImageUrl']!,
                ),
              ),
            ),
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
          child: StreamBuilder<QuerySnapshot>(
          stream: FirestoreService.getJobPostsStream(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('Ralat: ${snapshot.error}'));
            }

            final allDocs = snapshot.data?.docs ?? [];

            // Filter
            final filtered = allDocs.where((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final mosque = (data['mosqueName'] ?? '')
                  .toString()
                  .toLowerCase();
              final desc = (data['description'] ?? '').toString().toLowerCase();
              final loc = (data['location'] ?? '').toString().toLowerCase();
              final strPayment = (data['payment'] ?? '').toString();
              final maxPayment = _extractMaxPayment(strPayment);

              final matchSearch = _appliedQuery.isEmpty
                  ? true
                  : mosque.contains(_appliedQuery.toLowerCase()) ||
                      desc.contains(_appliedQuery.toLowerCase()) ||
                      loc.contains(_appliedQuery.toLowerCase());
              final matchLoc =
                  _appliedLocation == null ||
                  data['location'] == _appliedLocation;

              // Match payment range via typed text
              final matchPayment = maxPayment == 0
                  ? true // if no number found in payment string, always show
                  : maxPayment >= _appliedMinPay &&
                      (_appliedMaxPay == null || maxPayment <= _appliedMaxPay!);

              return matchSearch && matchLoc && matchPayment;
            }).toList();

            // Build unique location list for dropdown
            final locations = allDocs
                .map(
                  (d) =>
                      (d.data() as Map<String, dynamic>)['location'] as String?,
                )
                .where((l) => l != null)
                .cast<String>()
                .toSet()
                .toList();

            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ----- Search bar + filter toggle -----
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            decoration: InputDecoration(
                              hintText: 'Cari nama masjid atau lokasi...',
                              prefixIcon: const Icon(Icons.search_outlined),
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 14,
                              ),
                            ),
                            onSubmitted: (_) => _applyFilters(),
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Filter toggle button
                        Material(
                          color: _showFilter ||
                                  _appliedLocation != null ||
                                  _appliedMinPay > 0 ||
                                  _appliedMaxPay != null
                              ? const Color(0xFF00A669)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () =>
                                setState(() => _showFilter = !_showFilter),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Icon(
                                Icons.tune,
                                color: _showFilter ||
                                        _appliedLocation != null ||
                                        _appliedMinPay > 0 ||
                                        _appliedMaxPay != null
                                    ? Colors.white
                                    : const Color(0xFF059669),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ----- Collapsible filter panel -----
                  if (_showFilter)
                    Container(
                      margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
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
                          const Text(
                            'Tapis Iklan',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 14),
                          // Location filter
                          DropdownButtonFormField<String>(
                            initialValue: selectedLocation,
                            onChanged: (v) =>
                                setState(() => selectedLocation = v),
                            decoration: InputDecoration(
                              labelText: 'Lokasi',
                              prefixIcon: const Icon(
                                Icons.location_on_outlined,
                                color: Color(0xFF059669),
                              ),
                              filled: true,
                              fillColor: const Color(0xFFF1F4F8),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            hint: const Text('Semua Lokasi'),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('Semua Lokasi'),
                              ),
                              ...locations.map(
                                (l) =>
                                    DropdownMenuItem(value: l, child: Text(l)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // Payment range
                          const Text(
                            'Julat Bayaran (RM)',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _minPayController,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    hintText: 'Min',
                                    prefixText: 'RM ',
                                    filled: true,
                                    fillColor: const Color(0xFFF1F4F8),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: BorderSide.none,
                                    ),
                                    contentPadding:
                                        const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  '–',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.grey,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: TextField(
                                  controller: _maxPayController,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    hintText: 'Maks',
                                    prefixText: 'RM ',
                                    filled: true,
                                    fillColor: const Color(0xFFF1F4F8),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: BorderSide.none,
                                    ),
                                    contentPadding:
                                        const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _clearFilters,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.grey,
                                    side: const BorderSide(
                                      color: Colors.grey,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text('Set Semula'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 2,
                                child: ElevatedButton.icon(
                                  onPressed: _applyFilters,
                                  icon: const Icon(Icons.search, size: 18),
                                  label: const Text('Cari Sekarang'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF059669),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          color: Color(0xFF059669),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Jawatan Tersedia (${filtered.length})',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (filtered.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(40),
                        child: Text(
                          'Tiada jawatan dijumpai.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20.0),
                      child: Column(
                        children: filtered.map((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          final jobId = doc.id;
                          final alreadyApplied = _appliedJobIds.contains(jobId);
                          return Column(
                            children: [
                              JobCard(
                                mosqueName: data['mosqueName'] ?? '',
                                location: data['location'] ?? '',
                                date: data['date'] ?? '',
                                payment: data['payment'] ?? '',
                                description: data['description'] ?? '',
                                requirements: data['requirements'] ?? '',
                                postedDate: data['postedDate'] is Timestamp
                                    ? _formatTimestamp(
                                        data['postedDate'] as Timestamp,
                                      )
                                    : (data['postedDate'] ?? '').toString(),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: 12,
                                  left: 4,
                                  right: 4,
                                ),
                                child: alreadyApplied
                                    ? Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.green.shade50,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFF059669),
                                            width: 0.5,
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.check_circle,
                                              color: Color(0xFF059669),
                                              size: 16,
                                            ),
                                            SizedBox(width: 6),
                                            Text(
                                              'Sudah Mohon',
                                              style: TextStyle(
                                                color: Color(0xFF059669),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    : ElevatedButton(
                                        onPressed: () => _applyForJob(jobId),
                                        style: ElevatedButton.styleFrom(
                                          minimumSize: const Size(
                                            double.infinity,
                                            44,
                                          ),
                                        ),
                                        child: const Text('Mohon Sekarang'),
                                      ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  const SizedBox(height: 20),
                ],
              ),
            );
          },
        ),
      ),
      ),
    );
  }

  String _formatTimestamp(Timestamp ts) {
    final d = ts.toDate();
    return '${d.day}/${d.month}/${d.year}';
  }
}
