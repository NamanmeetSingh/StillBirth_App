import 'package:flutter/material.dart';
import './getting_started_page.dart';
import './signup_page.dart';
import './home_page.dart';
import './details_page.dart';

void main() {
  runApp(const PregnancyApp());
}

class PregnancyApp extends StatelessWidget {
  const PregnancyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pregnancy App',
      theme: ThemeData.dark(),
      initialRoute: '/',
      routes: {
        '/': (context) => GettingStartedPage(),
        '/signup': (context) => SignUpPage(),
        '/home': (context) => HomePage(),
        '/details': (context) => DetailsPage(),
      },
    );
  }
}