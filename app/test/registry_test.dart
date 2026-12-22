import 'dart:convert';
import 'dart:io';

import 'package:aavin_animal_id/domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('enrollment sends stored photos to recognition and records a match',
      () async {
    final directory = await Directory.systemTemp.createTemp('aavin-test-');
    addTearDown(() => directory.delete(recursive: true));
    final registry = Registry()
      ..directory = directory
      ..model =
          jsonDecode(await rootBundle.loadString('assets/recognition.json'));
    final photo = File('${directory.path}/query.jpg');
    await photo.writeAsBytes([1, 2, 3]);

    final animal = await registry
        .register('Ponni', 'Crossbred', 'Test village', [photo.path]);
    expect(await File(animal.photos.single).exists(), isTrue);

    const channel = MethodChannel('aavin/muzzle');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'recognize');
      expect(call.arguments['path'], photo.path);
      expect(call.arguments['references'], [
        {'animalId': animal.id, 'path': animal.photos.single}
      ]);
      expect(call.arguments['model']['version'], 'sift-logistic-1');
      return {
        'status': 'matched',
        'animalId': animal.id,
        'referencePath': animal.photos.single,
        'inliers': 36,
        'runnerUp': 0,
        'score': 0.95,
        'points': 150,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final match = await registry.recognize(photo.path);
    expect(registry.animalById(match.animalId)?.label, 'Ponni');
    await registry.record(match);

    final saved = jsonDecode(
        await File('${directory.path}/registry.json').readAsString());
    expect(saved['animals'][0]['id'], animal.id);
    expect(saved['history'][0]['status'], 'matched');
    expect(saved['history'][0]['animalId'], animal.id);
  });
}
