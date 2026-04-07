import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart';

class FirestoreService {
  static final _db = FirebaseFirestore.instance;

  // ─── User Profile ────────────────────────────────────────────────────

  /// Get current user's profile document
  static Future<Map<String, dynamic>?> getMyProfile() async {
    if (AuthService.uid == null) return null;
    final doc = await _db.collection('users').doc(AuthService.uid).get();
    return doc.data();
  }

  /// Update current user's profile
  static Future<void> updateProfile(Map<String, dynamic> data) async {
    if (AuthService.uid == null) return;
    print('DEBUG: Updating profile for ${AuthService.uid} with $data');
    await _db
        .collection('users')
        .doc(AuthService.uid)
        .set(data, SetOptions(merge: true));
    print('DEBUG: Profile update success');
  }

  // ─── Job Posts ───────────────────────────────────────────────────────

  /// Stream of ALL job posts (for imams to browse)
  static Stream<QuerySnapshot> getJobPostsStream() {
    return _db
        .collection('jobPosts')
        .orderBy('postedDate', descending: true)
        .snapshots();
  }

  /// Stream of job posts by this admin
  static Stream<QuerySnapshot> getMyJobPostsStream() {
    return _db
        .collection('jobPosts')
        .where('adminUid', isEqualTo: AuthService.uid)
        .snapshots();
  }

  /// Create a new job post
  static Future<String> createJobPost({
    required String mosqueName,
    required String location,
    required String date,
    required String payment,
    required String description,
    required String requirements,
  }) async {
    final ref = await _db.collection('jobPosts').add({
      'adminUid': AuthService.uid,
      'mosqueName': mosqueName,
      'location': location,
      'date': date,
      'payment': payment,
      'description': description,
      'requirements': requirements,
      'postedDate': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Delete a job post
  static Future<void> deleteJobPost(String jobId) async {
    await _db.collection('jobPosts').doc(jobId).delete();
  }

  // ─── Applications ────────────────────────────────────────────────────

  /// Imam applies for a job
  static Future<void> applyForJob({
    required String jobId,
    required Map<String, dynamic> imamData,
  }) async {
    // Check if already applied
    final existing = await _db
        .collection('applications')
        .where('jobId', isEqualTo: jobId)
        .where('imamUid', isEqualTo: AuthService.uid)
        .get();
    if (existing.docs.isNotEmpty) return; // Already applied

    // Fetch the job post to get the adminUid
    final jobDoc = await _db.collection('jobPosts').doc(jobId).get();
    final jobData = jobDoc.data();
    final adminUid = jobData?['adminUid'] as String?;

    await _db.collection('applications').add({
      'jobId': jobId,
      'adminUid': adminUid, // Added adminUid for easier querying
      'imamUid': AuthService.uid,
      'imamName': imamData['name'] ?? '',
      'imamEmail': imamData['email'] ?? '',
      'imamPhone': imamData['phone'] ?? '',
      'imamLocation': imamData['location'] ?? '',
      'imamBio': imamData['bio'] ?? '',
      'imamProfileImage': imamData['profileImageUrl'] ?? '',
      'certificateUrl': imamData['certificateUrl'] ?? '',
      'recordingUrl': imamData['recordingUrl'] ?? '',
      'certificates': imamData['sijil'] ?? '',
      'appliedAt': FieldValue.serverTimestamp(),
      'status': 'pending',
    });
  }

  /// Stream of applications for all admin's job posts
  static Stream<QuerySnapshot> getApplicationsForAdmin() {
    return _db
        .collection('applications')
        .where('adminUid', isEqualTo: AuthService.uid)
        .snapshots();
  }

  /// Stream of all applications for jobs owned by this admin
  /// (uses jobIds list fetched separately)
  static Stream<QuerySnapshot> getApplicationsByJobIds(List<String> jobIds) {
    if (jobIds.isEmpty) {
      return const Stream.empty();
    }
    return _db
        .collection('applications')
        .where('jobId', whereIn: jobIds)
        .snapshots();
  }

  /// Update application status (accept / reject)
  static Future<void> updateApplicationStatus(
    String applicationId,
    String status, // 'accepted' or 'rejected'
  ) async {
    await _db.collection('applications').doc(applicationId).update({
      'status': status,
    });
  }

  /// Stream of imam's own applications
  static Stream<QuerySnapshot> getMyApplications() {
    return _db
        .collection('applications')
        .where('imamUid', isEqualTo: AuthService.uid)
        .snapshots();
  }
}
