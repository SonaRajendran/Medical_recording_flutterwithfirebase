import 'dart:convert';
import 'dart:typed_data'; // Import Uint8List
import 'package:hive/hive.dart';

part 'treatment.g.dart';

@HiveType(typeId: 1)
class Treatment extends HiveObject {
  @HiveField(0)
  DateTime date;

  @HiveField(1)
  String diagnosis;

  @HiveField(2)
  String notes;

  @HiveField(3)
  Uint8List? imageBytes; // New field for image data

  Treatment({
    required this.date,
    required this.diagnosis,
    required this.notes,
    this.imageBytes,
  });

  // ... existing Hive code

  // Convert a Treatment object to a JSON-compatible Map
  Map<String, dynamic> toJson() {
    return {
      'date': date.toIso8601String(),
      'diagnosis': diagnosis,
      'notes': notes,
      'imageBytes': imageBytes != null ? base64UrlEncode(imageBytes!) : null,
    };
  }

  // Create a Treatment object from a JSON-compatible Map
  factory Treatment.fromJson(Map<String, dynamic> json) {
    return Treatment(
      date: DateTime.parse(json['date']),
      diagnosis: json['diagnosis'],
      notes: json['notes'],
      imageBytes: json['imageBytes'] != null
          ? base64Url.decode(json['imageBytes'])
          : null,
    );
  }
}
