import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:medical_record_system/firebase_options.dart';
import 'package:medical_record_system/screens/patient_list_screen.dart';
import 'package:medical_record_system/screens/registration_page.dart';
import 'package:path_provider/path_provider.dart';
import 'models/patient.dart';
import 'models/treatment.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'screens/login_screen.dart'; // Import the new screen

const _secureStorage = FlutterSecureStorage();
const _encryptionKeyName = 'hive_encryption_key';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Add this line to initialize Firebase before any other Firebase calls
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  ); // This is the crucial line

  // --- Hive Initialization and Encryption Setup ---
  var key;
  if (!kIsWeb) {
    final appDocumentDir = await getApplicationDocumentsDirectory();
    Hive.init(appDocumentDir.path);
    key = await _secureStorage.read(key: _encryptionKeyName);
    if (key == null) {
      final newKey = Hive.generateSecureKey();
      key = base64UrlEncode(newKey);
      await _secureStorage.write(key: _encryptionKeyName, value: key);
    }
  } else {
    await Hive.initFlutter();
    await Hive.openBox('settings');
    key = await Hive.box('settings').get(_encryptionKeyName);
    if (key == null) {
      final newKey = Hive.generateSecureKey();
      key = base64UrlEncode(newKey);
      await Hive.box('settings').put(_encryptionKeyName, key);
    }
  }

  Hive.registerAdapter(PatientAdapter());
  Hive.registerAdapter(TreatmentAdapter());

  await Hive.openBox<Patient>(
    'patients',
    encryptionCipher: HiveAesCipher(base64Url.decode(key)),
  );

  // We need to ensure the 'settings' box is opened for the login screen to work
  if (!Hive.isBoxOpen('settings')) {
    await Hive.openBox('settings');
  }

  // --- Start the Firebase Synchronization Service ---
  // FirebaseSyncService().startSync();

  // Determine the starting page
  final settingsBox = Hive.box('settings');
  final bool isUserRegistered = settingsBox.get('password') != null;

  runApp(MyApp(isUserRegistered: isUserRegistered));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required bool isUserRegistered});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Medical Records',
      theme: ThemeData(primarySwatch: Colors.blue),
      // This is the key change: use StreamBuilder to check auth state
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          // If the connection is active and data is available (user logged in)
          if (snapshot.connectionState == ConnectionState.active) {
            if (snapshot.hasData) {
              // User is logged in, show the PatientListScreen
              return const PatientListScreen();
            } else {
              // No user is logged in, show the Registration/Login flow
              final settingsBox = Hive.box('settings');
              final bool isUserRegistered = settingsBox.get('password') != null;

              if (isUserRegistered) {
                return const LoginScreen();
              } else {
                return const RegistrationPage();
              }
            }
          }
          // While waiting, show a loading indicator
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        },
      ),
    );
  }
}
