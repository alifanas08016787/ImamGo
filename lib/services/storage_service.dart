import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart';

class StorageService {
  static final _db = FirebaseFirestore.instance;

  // TODO: Gantikan dengan maklumat akaun Cloudinary anda
  static const String _cloudName = 'dgo8zdkix';
  static const String _uploadPreset = 'imamgo_preset';

  /// Helper to upload file to Cloudinary
  static Future<String> _uploadToCloudinary(Uint8List bytes, String fileName, String folder) async {
    // Change to auto/upload so PDF and video bytes are not corrupted by Cloudinary image processing
    final url = Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/auto/upload');
    
    final request = http.MultipartRequest('POST', url)
      ..fields['upload_preset'] = _uploadPreset
      ..fields['folder'] = folder
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: fileName,
        ),
      );

    final response = await request.send();
    if (response.statusCode == 200) {
      final responseData = await response.stream.bytesToString();
      final json = jsonDecode(responseData);
      return json['secure_url'] as String;
    } else {
      final errorData = await response.stream.bytesToString();
      throw Exception('Gagal muat naik: ${response.statusCode} - $errorData');
    }
  }

  /// Upload a PDF certificate file and save URL to Firestore
  static Future<String> uploadCertificatePdf(Uint8List bytes, String fileName) async {
    final url = await _uploadToCloudinary(bytes, fileName, 'sijil/${AuthService.uid}');

    // Save URL to user doc
    await _db.collection('users').doc(AuthService.uid).update({
      'certificateUrl': url,
    });
    return url;
  }

  /// Upload a video / audio recording and save URL to Firestore
  static Future<String> uploadRecording(Uint8List bytes, String fileName) async {
    final url = await _uploadToCloudinary(bytes, fileName, 'rakaman/${AuthService.uid}');

    // Save URL to user doc
    await _db.collection('users').doc(AuthService.uid).update({
      'recordingUrl': url,
    });
    return url;
  }

  /// Upload a profile picture and save URL to Firestore
  static Future<String> uploadProfilePicture(Uint8List bytes, String fileName) async {
    final url = await _uploadToCloudinary(bytes, fileName, 'profile_pictures/${AuthService.uid}');

    // Save URL to user doc
    await _db.collection('users').doc(AuthService.uid).update({
      'profileImageUrl': url,
    });
    return url;
  }
}
