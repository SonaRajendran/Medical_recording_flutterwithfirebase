import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/patient.dart';

class PatientFormScreen extends StatefulWidget {
  final Patient? patient;
  final int? index;

  const PatientFormScreen({super.key, this.patient, this.index});

  @override
  State<PatientFormScreen> createState() => _PatientFormScreenState();
}

class _PatientFormScreenState extends State<PatientFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _ageController;
  late TextEditingController _conditionsController;

  @override
  void initState() {
    super.initState();
    // Initialize controllers with patient data if it exists
    _nameController = TextEditingController(text: widget.patient?.name ?? '');
    _ageController = TextEditingController(
      text: widget.patient?.age.toString() ?? '',
    );
    _conditionsController = TextEditingController(
      text: widget.patient?.conditions.join(', ') ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _conditionsController.dispose();
    super.dispose();
  }

  void _savePatient() async {
    if (_formKey.currentState!.validate()) {
      final name = _nameController.text;
      final age = int.tryParse(_ageController.text) ?? 0;
      final conditions = _conditionsController.text
          .split(',')
          .map((e) => e.trim())
          .toList();
      final box = Hive.box<Patient>('patients');

      if (widget.patient == null) {
        // Create and add a new patient
        final newPatient = Patient(
          name: name,
          age: age,
          conditions: conditions,
        );
        await box.add(newPatient);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Patient added successfully!')),
          );
        }
      } else {
        // Update the existing patient
        widget.patient!.name = name;
        widget.patient!.age = age;
        widget.patient!.conditions = conditions;
        await widget.patient!.save();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Patient updated successfully!')),
          );
        }
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.patient == null ? 'Add Patient' : 'Edit Patient'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Patient Name'),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a name';
                  }
                  return null;
                },
              ),
              TextFormField(
                controller: _ageController,
                decoration: const InputDecoration(labelText: 'Age'),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || int.tryParse(value) == null) {
                    return 'Please enter a valid age';
                  }
                  return null;
                },
              ),
              TextFormField(
                controller: _conditionsController,
                decoration: const InputDecoration(
                  labelText: 'Medical Conditions (comma-separated)',
                ),
                validator: (value) {
                  return null;
                },
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _savePatient,
                child: Text(widget.patient == null ? 'Save' : 'Update'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
