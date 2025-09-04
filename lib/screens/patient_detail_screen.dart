import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import '../models/patient.dart';
import '../models/treatment.dart';
import 'patient_form_screen.dart';

class PatientDetailScreen extends StatefulWidget {
  final Patient patient;

  const PatientDetailScreen({required this.patient, super.key});

  @override
  State<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends State<PatientDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _treatmentFormKey = GlobalKey<FormState>();
  final _diagnosisController = TextEditingController();
  final _notesController = TextEditingController();
  Uint8List? _selectedImageBytes;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _diagnosisController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      final bytes = await image.readAsBytes();
      setState(() {
        _selectedImageBytes = bytes;
      });
    }
  }

  void _addTreatment() async {
    if (_treatmentFormKey.currentState!.validate()) {
      final newTreatment = Treatment(
        date: DateTime.now(),
        diagnosis: _diagnosisController.text,
        notes: _notesController.text,
        imageBytes: _selectedImageBytes, // Pass the image bytes
      );

      final patient = Hive.box<Patient>('patients').get(widget.patient.key);
      if (patient != null) {
        patient.treatments.add(newTreatment);
        await patient.save();
        _diagnosisController.clear();
        _notesController.clear();
        _selectedImageBytes = null; // Clear the selected image
        setState(() {}); // Update the UI to reflect changes
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Treatment added successfully!')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.patient.name}\'s Record'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      PatientFormScreen(patient: widget.patient),
                ),
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Info'),
            Tab(text: 'Treatments'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildPatientInfoTab(), _buildTreatmentHistoryTab()],
      ),
    );
  }

  Widget _buildPatientInfoTab() {
    // ... same as before
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Patient Details',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const Divider(),
          ListTile(title: const Text('ID'), subtitle: Text(widget.patient.id)),
          ListTile(
            title: const Text('Age'),
            subtitle: Text('${widget.patient.age} years'),
          ),
          ListTile(
            title: const Text('Medical Conditions'),
            subtitle: Text(widget.patient.conditions.join(', ')),
          ),
        ],
      ),
    );
  }

  Widget _buildTreatmentHistoryTab() {
    return ValueListenableBuilder(
      valueListenable: Hive.box<Patient>('patients').listenable(),
      builder: (context, box, _) {
        final currentPatient = box.get(widget.patient.key);
        final treatments = currentPatient?.treatments ?? [];

        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add New Treatment',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              Form(
                key: _treatmentFormKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _diagnosisController,
                      decoration: const InputDecoration(labelText: 'Diagnosis'),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter a diagnosis';
                        }
                        return null;
                      },
                    ),
                    TextFormField(
                      controller: _notesController,
                      decoration: const InputDecoration(labelText: 'Notes'),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter notes';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Image picker and preview
                    ElevatedButton.icon(
                      onPressed: _pickImage,
                      icon: const Icon(Icons.image),
                      label: const Text('Add Image'),
                    ),
                    if (_selectedImageBytes != null)
                      Container(
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        height: 100,
                        child: Image.memory(_selectedImageBytes!),
                      ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _addTreatment,
                      child: const Text('Add Treatment'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Previous Treatments',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              Expanded(
                child: ListView.builder(
                  itemCount: treatments.length,
                  itemBuilder: (context, index) {
                    final treatment = treatments[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      child: ListTile(
                        title: Text(treatment.diagnosis),
                        subtitle: Text(
                          '${treatment.notes}\nDate: ${treatment.date.toLocal().toString().split(' ')[0]}',
                        ),
                        // Display the image if it exists
                        trailing: treatment.imageBytes != null
                            ? Image.memory(
                                treatment.imageBytes!,
                                width: 50,
                                height: 50,
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
