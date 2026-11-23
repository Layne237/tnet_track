import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:tnet_track/data/services/storage_service.dart';

void main() {
  group('StorageService', () {
    test('mock mode returns a deterministic URL without a network call', () async {
      final client = MockClient((request) async => throw StateError('unexpected network call'));
      final service = StorageService(client: client);

      final url = await service.uploadMaterial(
        trainingId: 'training-1',
        fileName: 'notes.pdf',
        bytes: utf8.encode('hello'),
      );

      expect(url, 'mock://storage/materials/training-1/notes.pdf');
    });

    test('Firebase mode posts bytes to Cloudinary and returns secure_url', () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(
          request.url.toString(),
          'https://api.cloudinary.com/v1_1/eysgijh2/auto/upload',
        );
        final body = utf8.decode(request.bodyBytes);
        expect(body, contains('name="upload_preset"'));
        expect(body, contains('ml_default'));
        expect(body, contains('name="folder"'));
        expect(body, contains('tnet-track/materials/training-1'));
        expect(body, contains('filename="notes.pdf"'));
        expect(body, contains('hello'));

        return http.Response(
          jsonEncode({'secure_url': 'https://res.cloudinary.com/demo/notes.pdf'}),
          200,
        );
      });
      final service = StorageService(client: client, useFirebase: true);

      final url = await service.uploadMaterial(
        trainingId: 'training-1',
        fileName: 'notes.pdf',
        bytes: utf8.encode('hello'),
      );

      expect(url, 'https://res.cloudinary.com/demo/notes.pdf');
    });

    test('Firebase mode surfaces Cloudinary error messages', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({'error': {'message': 'Invalid upload preset'}}),
          400,
        );
      });
      final service = StorageService(client: client, useFirebase: true);

      expect(
        () => service.uploadMaterial(
          trainingId: 'training-1',
          fileName: 'notes.pdf',
          bytes: utf8.encode('hello'),
        ),
        throwsA(
          isA<Exception>().having(
            (error) => error.toString(),
            'message',
            contains('Invalid upload preset'),
          ),
        ),
      );
    });

    test('Firebase mode throws when secure_url is missing', () async {
      final client = MockClient((request) async => http.Response('{}', 200));
      final service = StorageService(client: client, useFirebase: true);

      expect(
        () => service.uploadMaterial(
          trainingId: 'training-1',
          fileName: 'notes.pdf',
          bytes: utf8.encode('hello'),
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
