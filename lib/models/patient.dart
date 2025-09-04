import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart'; // Add uuid package to pubspec.yaml
import 'treatment.dart';

part 'patient.g.dart';

@HiveType(typeId: 0)
class Patient extends HiveObject {
  @HiveField(0)
  String id; // Unique patient ID

  @HiveField(1)
  String name;

  @HiveField(2)
  int age;

  @HiveField(3)
  List<String> conditions;

  @HiveField(4)
  List<Treatment> treatments; // New list of treatments

  Patient({
    String? id,
    required this.name,
    required this.age,
    required this.conditions,
    List<Treatment>? treatments,
  }) : id = id ?? const Uuid().v4(), // Generate a UUID if no ID is provided
       treatments = treatments ?? [];

  // ... existing Hive code

  // Convert a Patient object to a JSON-compatible Map
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'age': age,
      'conditions': conditions,
      'treatments': treatments.map((t) => t.toJson()).toList(),
    };
  }

  // Create a Patient object from a JSON-compatible Map
  factory Patient.fromJson(Map<String, dynamic> json) {
    // Handle 'treatments' possibly being null
    final treatmentsJson = json['treatments'] as List<dynamic>?;
    final treatmentsList = treatmentsJson != null
        ? treatmentsJson
              .map(
                (tJson) => Treatment.fromJson(Map<String, dynamic>.from(tJson)),
              )
              .toList()
        : <Treatment>[];

    // Handle 'conditions' possibly being null
    final conditionsList = json['conditions'] != null
        ? List<String>.from(json['conditions'])
        : <String>[];

    return Patient(
      id: json['id'],
      name: json['name'],
      age: json['age'],
      conditions: conditionsList,
      treatments: treatmentsList,
    );
  }
}
