import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  static final _auth = FirebaseAuth.instance;
  static final _db = FirebaseFirestore.instance;

  // Current logged-in user
  static User? get currentUser => _auth.currentUser;
  static String? get uid => _auth.currentUser?.uid;

  // Stream of auth state changes
  static Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Fetch role of current user ('imam' or 'admin')
  static Future<String?> getUserRole() async {
    if (uid == null) return null;
    final doc = await _db.collection('users').doc(uid).get();
    return doc.data()?['role'] as String?;
  }

  /// Login with email & password. Returns role on success.
  static Future<String> signIn(String email, String password) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final doc = await _db.collection('users').doc(cred.user!.uid).get();
    final role = doc.data()?['role'] as String? ?? 'imam';
    return role;
  }

  /// Register imam
  static Future<String> registerImam({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String location,
    required String sijil,
    required String bio,
  }) async {
    UserCredential cred;
    try {
      print('DEBUG: Starting Auth createUserWithEmailAndPassword...');
      cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      print('DEBUG: Auth Success: ${cred.user?.uid}');
    } catch (e) {
      print('DEBUG: Auth Error: $e');
      throw 'AUTH_ERROR: $e';
    }

    try {
      print('DEBUG: Starting Firestore user doc creation...');
      await _db.collection('users').doc(cred.user!.uid).set({
        'name': name,
        'email': email.trim(),
        'phone': phone,
        'location': location,
        'sijil': sijil,
        'bio': bio,
        'role': 'imam',
        'createdAt': FieldValue.serverTimestamp(),
      });
      print('DEBUG: Firestore Success');
    } catch (e) {
      print('DEBUG: Firestore Error: $e');
      throw 'FIRESTORE_ERROR: $e';
    }
    return 'imam';
  }

  /// Register admin masjid
  static Future<String> registerAdmin({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String mosqueName,
    required String location,
    required String postalCode,
    required String address,
  }) async {
    UserCredential cred;
    try {
      print('DEBUG: Starting Auth createUserWithEmailAndPassword (Admin)...');
      cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      print('DEBUG: Auth Success: ${cred.user?.uid}');
    } catch (e) {
      print('DEBUG: Auth Error: $e');
      throw 'AUTH_ERROR: $e';
    }

    try {
      print('DEBUG: Starting Firestore user doc creation (Admin)...');
      await _db.collection('users').doc(cred.user!.uid).set({
        'name': name,
        'email': email.trim(),
        'phone': phone,
        'mosqueName': mosqueName,
        'location': location,
        'postalCode': postalCode,
        'address': address,
        'role': 'admin',
        'createdAt': FieldValue.serverTimestamp(),
      });
      print('DEBUG: Firestore Success (Admin)');
    } catch (e) {
      print('DEBUG: Firestore Error: $e');
      throw 'FIRESTORE_ERROR: $e';
    }
    return 'admin';
  }

  /// Sign out
  static Future<void> signOut() async {
    await _auth.signOut();
  }
}
