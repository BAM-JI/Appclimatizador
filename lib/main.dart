import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'dashboard_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Inicializa Firebase de forma nativa en tu dispositivo
 // await Firebase.initializeApp();
 // Inicialización con configuración explícita para Flutter Web
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: "AIzaSyBiMlMsrYWp7H0cx9A1_l6d-3i3on7V2wk",
      authDomain: "climatizador-iot.firebaseapp.com",
      databaseURL: "https://climatizador-iot-default-rtdb.firebaseio.com",
      projectId: "climatizador-iot",
      storageBucket: "climatizador-iot.firebasestorage.app",
      messagingSenderId: "430558393516",
      appId: "1:430558393516:web:003fd7b74200aefedf9b09",
      measurementId: "G-L8EEDS4L32",
    ),
  );
  
  runApp(const ClimatizadorApp());
}

class ClimatizadorApp extends StatelessWidget {
  const ClimatizadorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Climatizador Inteligente',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark, // Estilo Streetwear/Dark moderno para la interfaz
        primarySwatch: Colors.orange,
      ),
      home: const DashboardScreen(),
    );
  }
}