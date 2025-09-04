// lib/screens/patient_list_screen.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:medical_record_system/screens/login_screen.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';
import 'package:csv/csv.dart';
import '../models/patient.dart';
import 'patient_form_screen.dart'; // Using the correct import path
import 'patient_detail_screen.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class PatientListScreen extends StatefulWidget {
  const PatientListScreen({super.key});

  @override
  State<PatientListScreen> createState() => _PatientListScreenState();
}

class _PatientListScreenState extends State<PatientListScreen> {
  final _searchController = TextEditingController();
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchText = _searchController.text.toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _logout() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (Route<dynamic> route) => false,
    );
  }

  Future<void> _exportData() async {
    if (kIsWeb) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data export is not supported on the web.'),
          ),
        );
      }
      return;
    }

    PermissionStatus status = await Permission.storage.request();
    if (!status.isGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Storage permission is required to export data.'),
          ),
        );
      }
      return;
    }

    final patientsBox = Hive.box<Patient>('patients');
    final patients = patientsBox.values.toList();

    if (patients.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('No data to export.')));
      }
      return;
    }

    List<List<dynamic>> csvData = [
      ['ID', 'Name', 'Age', 'Conditions', 'Treatments'],
    ];

    for (var patient in patients) {
      String conditions = patient.conditions.join(', ');
      String treatments = patient.treatments
          .map(
            (t) => '${t.date.toIso8601String()}: ${t.diagnosis} - ${t.notes}',
          )
          .join('; ');

      csvData.add([
        patient.id,
        patient.name,
        patient.age,
        conditions,
        treatments,
      ]);
    }

    String csvString = const ListToCsvConverter().convert(csvData);
    final directory = await getApplicationDocumentsDirectory();
    final file = File(
      '${directory.path}/medical_records_${DateTime.now().toIso8601String()}.csv',
    );

    try {
      await file.writeAsString(csvString);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Data exported to ${file.path}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to export data: $e')));
      }
    }
  }

  Future<void> _importData() async {
    if (kIsWeb) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('File import is not supported on the web.'),
          ),
        );
      }
      return;
    }

    // 1. Pick a file
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );

    if (result == null) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('No file selected.')));
      }
      return;
    }

    try {
      final file = File(result.files.single.path!);
      final csvString = await file.readAsString();

      // 2. Parse the CSV data
      List<List<dynamic>> rowsAsListOfLists = const CsvToListConverter()
          .convert(csvString);

      if (rowsAsListOfLists.isEmpty || rowsAsListOfLists[0][0] != 'ID') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Invalid CSV file format.')),
          );
        }
        return;
      }

      final patientsBox = Hive.box<Patient>('patients');
      int importCount = 0;

      // 💡 Add this line to see what's being imported.
      print(
        'Attempting to import ${rowsAsListOfLists.length - 1} records from CSV.',
      );

      // Clear existing data before importing to prevent duplicates
      await patientsBox.clear();

      // Skip the header row (index 0)
      for (int i = 1; i < rowsAsListOfLists.length; i++) {
        final row = rowsAsListOfLists[i];
        if (row.length < 5) continue;

        try {
          final patient = Patient(
            id: row[0].toString(),
            name: row[1].toString(),
            // Use tryParse to avoid an error if the age is not a number
            age: int.tryParse(row[2].toString()) ?? 0,
            conditions: row[3]
                .toString()
                .split(',')
                .map((e) => e.trim())
                .toList(),
            treatments: [],
          );

          await patientsBox.put(patient.id, patient);
          importCount++;
        } catch (e) {
          debugPrint('Error parsing row: $e');
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Successfully imported $importCount patient records.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to import data: $e')));
      }
    }
  }

  Future<void> _syncToFirebase() async {
    try {
      final patientsBox = Hive.box<Patient>('patients');
      final patients = patientsBox.values.toList();
      final user = FirebaseAuth.instance.currentUser;

      if (user != null) {
        final patientsCollection = FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('patients');

        // Clear the cloud collection first to prevent duplicates
        final snapshot = await patientsCollection.get();
        for (var doc in snapshot.docs) {
          await doc.reference.delete();
        }

        // Add all local patients to Firebase
        for (var patient in patients) {
          await patientsCollection.doc(patient.id).set(patient.toJson());
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Data successfully synced to the cloud.'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to sync data: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Patient Records 🏥'),
        actions: [
          IconButton(
            icon: const Icon(Icons.download),
            onPressed: _exportData,
            tooltip: 'Export Data',
          ),
          IconButton(
            icon: const Icon(Icons.upload_file),
            onPressed: _importData,
            tooltip: 'Import Data',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
          IconButton(
            icon: const Icon(Icons.sync),
            onPressed: _syncToFirebase,
            tooltip: 'Sync with Cloud',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                labelText: 'Search by Name',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: Hive.box<Patient>('patients').listenable(),
              builder: (context, Box<Patient> box, _) {
                final filteredPatients = box.values
                    .where(
                      (patient) =>
                          patient.name.toLowerCase().contains(_searchText),
                    )
                    .toList();

                if (filteredPatients.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.person_add_disabled,
                          size: 80,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 16),
                        Text(
                          'No patient records found.',
                          style: TextStyle(fontSize: 18, color: Colors.grey),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Tap the "+" button to add a new patient.',
                          style: TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: filteredPatients.length,
                  itemBuilder: (context, index) {
                    final patient = filteredPatients[index];
                    return Dismissible(
                      key: Key(patient.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: Colors.red,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      confirmDismiss: (direction) async {
                        return await showDialog<bool>(
                          context: context,
                          builder: (context) {
                            return AlertDialog(
                              title: const Text('Delete Patient'),
                              content: Text(
                                'Are you sure you want to delete ${patient.name}\'s record?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(context).pop(false),
                                  child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(context).pop(true),
                                  child: const Text('Delete'),
                                ),
                              ],
                            );
                          },
                        );
                      },
                      onDismissed: (direction) {
                        box.delete(patient.key);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('${patient.name} record dismissed.'),
                          ),
                        );
                      },
                      child: Card(
                        margin: const EdgeInsets.all(8.0),
                        child: ListTile(
                          title: Text(patient.name),
                          subtitle: Text('ID: ${patient.id}'),
                          trailing: IconButton(
                            icon: const Icon(Icons.edit, color: Colors.blue),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      PatientFormScreen(patient: patient),
                                ),
                              );
                            },
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    PatientDetailScreen(patient: patient),
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const PatientFormScreen()),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
