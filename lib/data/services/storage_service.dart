import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/config/backend_config.dart';

const String cloudinaryCloudName = String.fromEnvironment(
  'CLOUDINARY_CLOUD_NAME',
  defaultValue: 'eysgijh2',
);
const String cloudinaryUploadPreset = String.fromEnvironment(
  'CLOUDINARY_UPLOAD_PRESET',
  defaultValue: 'ml_default',
);

/// Uploads training materials to Cloudinary's unsigned upload API when the
/// app is running against real Firebase. In mock mode it returns a
/// deterministic local URL without making any network call.
class StorageService {
  StorageService({http.Client? client, bool? useFirebase})
      : _client = client ?? http.Client(),
        _useFirebase = useFirebase ?? kUseFirebase;

  final http.Client _client;
  final bool _useFirebase;

  Future<String> uploadMaterial({
    required String trainingId,
    required String fileName,
    required List<int> bytes,
  }) async {
    if (!_useFirebase) {
      return 'mock://storage/materials/$trainingId/$fileName';
    }

    final uri = Uri.https('api.cloudinary.com', '/v1_1/$cloudinaryCloudName/auto/upload');
    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = cloudinaryUploadPreset
      ..fields['folder'] = 'tnet-track/materials/$trainingId'
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName));

    final response = await _client.send(request);
    final body = await response.stream.bytesToString();
    final decoded = _decodeBody(body);

    if (response.statusCode != 200) {
      final error = decoded?['error'];
      final message = error is Map ? error['message']?.toString() : decoded?['message']?.toString();
      throw Exception(
        'Cloudinary upload failed (${response.statusCode}): ${message ?? (body.isEmpty ? 'no error message returned' : body)}',
      );
    }

    final secureUrl = decoded?['secure_url']?.toString();
    if (secureUrl == null || secureUrl.isEmpty) {
      throw const FormatException('Cloudinary response did not include secure_url');
    }
    return secureUrl;
  }

  Map<String, dynamic>? _decodeBody(String body) {
    if (body.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}
