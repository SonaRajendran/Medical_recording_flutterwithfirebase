// lib/services/firebase_sync_service.dart

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Import Firebase Auth

import '../models/patient.dart';

class FirebaseSyncService {
  final _database = FirebaseDatabase.instance.ref();
  final _auth = FirebaseAuth.instance; // Instance of Firebase Auth
  static final FirebaseSyncService _instance = FirebaseSyncService._internal();

  factory FirebaseSyncService() {
    return _instance;
  }

  FirebaseSyncService._internal();

  void startSync() {
    // We only start syncing after a user is logged in
    _auth.authStateChanges().listen((User? user) {
      if (user != null) {
        final patientsBox = Hive.box<Patient>('patients');

        // Listen for local Hive changes to push to Firebase
        patientsBox.listenable().addListener(() {
          _syncPatientsToCloud(patientsBox.values.toList(), user.uid);
        });

        // Initial sync
        _syncPatientsToCloud(patientsBox.values.toList(), user.uid);

        // Listen for cloud changes to pull into Hive
        _listenForCloudChanges(user.uid);
      }
    });
  }

  // Pushes local data to the cloud under the user's UID
  void _syncPatientsToCloud(List<Patient> localPatients, String uid) {
    if (kDebugMode) {
      print('Syncing patients to Firebase for UID: $uid');
    }
    final patientsRef = _database.child('users').child(uid).child('patients');
    for (var patient in localPatients) {
      patientsRef.child(patient.id).set(patient.toJson());
    }
  }

  // Listens for cloud changes under the user's UID
  void _listenForCloudChanges(String uid) {
    _database.child('users').child(uid).child('patients').onValue.listen((
      event,
    ) {
      if (kDebugMode) {
        print('Cloud changes detected. Pulling to Hive...');
      }
      final patientsBox = Hive.box<Patient>('patients');
      final data = event.snapshot.value;

      if (data != null && data is Map) {
        patientsBox.clear();
        data.forEach((key, value) {
          final patient = Patient.fromJson(Map<String, dynamic>.from(value));
          patientsBox.put(patient.id, patient);
        });
      }
    });
  }
}
