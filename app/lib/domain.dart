import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class Animal {
  const Animal(
      {required this.id,
      required this.label,
      required this.breed,
      required this.village,
      required this.registeredAt,
      required this.photos});

  final String id;
  final String label;
  final String breed;
  final String village;
  final String registeredAt;
  final List<String> photos;

  factory Animal.fromJson(Map<String, dynamic> data) => Animal(
        id: data['id'] as String,
        label: data['label'] as String,
        breed: data['breed'] as String,
        village: data['village'] as String,
        registeredAt: data['registeredAt'] as String,
        photos: List<String>.from(data['photos'] as List),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'breed': breed,
        'village': village,
        'registeredAt': registeredAt,
        'photos': photos
      };
}

class Verification {
  const Verification(
      {required this.status,
      required this.timestamp,
      required this.animalId,
      required this.inliers});
  final String status;
  final String timestamp;
  final String? animalId;
  final int inliers;
  factory Verification.fromJson(Map<String, dynamic> data) => Verification(
        status: data['status'] as String,
        timestamp: data['timestamp'] as String,
        animalId: data['animalId'] as String?,
        inliers: data['inliers'] as int,
      );
  Map<String, dynamic> toJson() => {
        'status': status,
        'timestamp': timestamp,
        'animalId': animalId,
        'inliers': inliers
      };
}

class MatchResult {
  MatchResult(Map<dynamic, dynamic> result)
      : status = result['status'] as String,
        animalId = result['animalId'] as String?,
        referencePath = result['referencePath'] as String?,
        inliers = (result['inliers'] as num).toInt(),
        runnerUp = (result['runnerUp'] as num).toInt(),
        score = (result['score'] as num).toDouble(),
        points = (result['points'] as num).toInt();
  final String status;
  final String? animalId;
  final String? referencePath;
  final int inliers;
  final int runnerUp;
  final double score;
  final int points;
}

String makeId() =>
    'AV-${DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase()}-${Random.secure().nextInt(65536).toRadixString(16).padLeft(4, '0').toUpperCase()}';

class Registry {
  late Directory directory;
  late Map<String, dynamic> model;
  final List<Animal> animals = [];
  final List<Verification> history = [];
  static const _channel = MethodChannel('aavin/muzzle');

  Future<void> initialize() async {
    directory = Directory(
        '${(await getApplicationDocumentsDirectory()).path}/animal_registry');
    await directory.create(recursive: true);
    model = jsonDecode(await rootBundle.loadString('assets/recognition.json'))
        as Map<String, dynamic>;
    final index = File('${directory.path}/registry.json');
    if (await index.exists()) {
      final data =
          jsonDecode(await index.readAsString()) as Map<String, dynamic>;
      animals.addAll((data['animals'] as List)
          .map((e) => Animal.fromJson(Map<String, dynamic>.from(e as Map))));
      history.addAll((data['history'] as List).map(
          (e) => Verification.fromJson(Map<String, dynamic>.from(e as Map))));
    }
  }

  Future<void> save() async {
    final pending = File('${directory.path}/registry.pending');
    await pending.writeAsString(
        jsonEncode({
          'animals': animals.map((a) => a.toJson()).toList(),
          'history': history.map((h) => h.toJson()).toList()
        }),
        flush: true);
    await pending.rename('${directory.path}/registry.json');
  }

  Animal? animalById(String? id) {
    for (final animal in animals) {
      if (animal.id == id) return animal;
    }
    return null;
  }

  Future<String> temporaryPhoto(Uint8List bytes) async {
    final cache = await getTemporaryDirectory();
    final photo = File('${cache.path}/${makeId()}.jpg');
    await photo.writeAsBytes(bytes, flush: true);
    return photo.path;
  }

  Future<Map<dynamic, dynamic>> inspect(String path) async => (await _channel
      .invokeMethod<Map<dynamic, dynamic>>('inspect', {'path': path}))!;

  Future<MatchResult> recognize(String path) async {
    final references = [
      for (final animal in animals)
        for (final photo in animal.photos)
          {'animalId': animal.id, 'path': photo}
    ];
    return compare(path, references);
  }

  Future<MatchResult> compare(
      String path, List<Map<String, String>> references) async {
    return MatchResult((await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'recognize',
        {'path': path, 'model': model, 'references': references}))!);
  }

  Future<Animal> register(
      String label, String breed, String village, List<String> images) async {
    final id = makeId();
    final folder = Directory('${directory.path}/$id');
    await folder.create(recursive: true);
    final saved = <String>[];
    try {
      for (var i = 0; i < images.length; i++) {
        final photo =
            await File(images[i]).copy('${folder.path}/muzzle_${i + 1}.jpg');
        saved.add(photo.path);
      }
      final animal = Animal(
          id: id,
          label: label,
          breed: breed,
          village: village,
          registeredAt: DateTime.now().toIso8601String(),
          photos: saved);
      animals.insert(0, animal);
      try {
        await save();
      } catch (_) {
        animals.remove(animal);
        rethrow;
      }
      return animal;
    } catch (_) {
      await folder.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> record(MatchResult result) async {
    final event = Verification(
        status: result.status,
        timestamp: DateTime.now().toIso8601String(),
        animalId: result.status == 'matched' ? result.animalId : null,
        inliers: result.inliers);
    history.insert(0, event);
    try {
      await save();
    } catch (_) {
      history.remove(event);
      rethrow;
    }
  }
}
