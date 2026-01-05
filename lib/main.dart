import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
// This import connects to the screen we created
import 'screens/home_screen.dart'; 

void main() async {
  // 1. Load the API Key safely (with a safety net for Web)
  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    print("⚠️ Could not load .env file. Using fallback or expecting hardcoded key.");
  }
  
  runApp(const LexiMateApp());
}

class LexiMateApp extends StatelessWidget {
  const LexiMateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LexiMate',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        // The "Dyslexia Friendly" Theme
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
        fontFamily: 'Roboto', // We will swap this for OpenDyslexic later
        scaffoldBackgroundColor: const Color(0xFFFFFDD0), // Cream color (reduces eye strain)
      ),
      home: const HomeScreen(), 
    );
  }
}