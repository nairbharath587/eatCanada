import 'package:eatCanada/services/firebase_messaging_service.dart';
import 'package:eatCanada/services/local_notifications_service.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

import 'firebase_options.dart';

// Screens
import 'screens/login_page.dart';
import 'screens/home_page.dart';
import 'screens/signup_page.dart';
import 'screens/admin_dashboard.dart';

// Widgets
import 'widgets/bottom_navigation_bar.dart';
import 'widgets/modern_app_bar.dart';

/// Global Firestore instance used across the app.
///
/// This allows any part of the app to access Firestore without repeatedly
/// calling `FirebaseFirestore.instance`.
final FirebaseFirestore db = FirebaseFirestore.instance;

/// App entry point.
///
/// Initializes Firebase and launches the [MyApp] widget.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final localNotificationsService = LocalNotificationsService.instance();
  await localNotificationsService.init();

  final firebaseMessagingService = FirebaseMessagingService.instance();
  await firebaseMessagingService.init(
    localNotificationsService: localNotificationsService,
  );

  runApp(const MyApp());
}

/// Root widget.
///
/// This class sets up global MaterialApp configuration such as:
///  - app title and theme,
///  - route table for navigation between screens,
///  - initial route configuration.
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'EatCanada',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
        textTheme: GoogleFonts.notoSansTextTheme(Theme.of(context).textTheme),
      ),
      initialRoute: '/',
      routes: <String, WidgetBuilder>{
        '/': (context) => const MyHomePage(),
        '/login': (context) => const LoginPage(),
        '/signup': (context) => const SignUpPage(),
        '/adminDashboard': (context) => Scaffold(
          appBar: const ModernAppBar(title: 'Admin Dashboard'),
          body: const AdminDashboardPage(),
        ),
        '/adminHome': (context) => const HomePage(role: UserRole.admin),
        '/staffHome': (context) => const HomePage(role: UserRole.staff),
        '/volunteerHome': (context) => const HomePage(role: UserRole.volunteer),
        '/clientHome': (context) => const HomePage(role: UserRole.client),
      },
    );
  }
}

///
/// Currently, this page only shows a single destination: **Login**.
class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  /// The index of the selected navigation item.
  int selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    // Determine which page to display based on [selectedIndex].
    final Widget page;
    switch (selectedIndex) {
      case 0:
        page = const LoginPage();
      default:
        page = const LoginPage();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool extendedRail = constraints.maxWidth >= 600;

        return Scaffold(
          body: Row(
            children: <Widget>[
              // Main content area displaying the current page.
              Expanded(
                child: Container(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: page,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
