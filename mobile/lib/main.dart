import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'services/auth_service.dart';
import 'services/deep_link_manager.dart';
import 'screens/invite_landing_screen.dart';
import 'screens/login_screen.dart';
import 'screens/main_navigation_screen.dart';
import 'providers/upload_provider.dart';
import 'providers/enhancement_provider.dart';
import 'providers/theme_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      debugPrint('✅ Firebase initialized successfully (fresh start).');
    } else {
      debugPrint('ℹ️ Firebase already initialized (${Firebase.apps.length} apps). Skipping init.');
    }
  } on FirebaseException catch (e) {
    if (e.code == 'duplicate-app') {
      debugPrint('ℹ️ Firebase default app already initialized natively.');
    } else {
      debugPrint('❌ Firebase initialization error: $e');
    }
  } catch (e) {
    debugPrint('❌ Firebase initialization error: $e');
  }

  // Initialize App Check and Firestore settings even if default app was auto-initialized natively
  try {
    await FirebaseAppCheck.instance.activate(
      androidProvider: kReleaseMode ? AndroidProvider.playIntegrity : AndroidProvider.debug,
      appleProvider: kReleaseMode ? AppleProvider.appAttest : AppleProvider.debug,
    );

    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
    debugPrint('✅ App Check and Firestore persistence configured');
  } catch (e) {
    debugPrint('⚠️ Post-init Firebase configuration warning: $e');
  }
  await DeepLinkManager().startListening();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => UploadProvider()),
        ChangeNotifierProvider(create: (_) => EnhancementProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider.value(value: DeepLinkManager()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2891BF);
    const darkBackground = Color(0xFF1E293B);

    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        return MaterialApp(
          title: 'Famoria Mobile',
          debugShowCheckedModeBanner: false,
          themeMode: themeProvider.themeMode,
          theme: ThemeData(
            useMaterial3: true,
            primaryColor: primaryColor,
            colorScheme: ColorScheme.fromSeed(
              seedColor: primaryColor,
              primary: primaryColor,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
            scaffoldBackgroundColor: Colors.white,
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              elevation: 0,
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            primaryColor: primaryColor,
            colorScheme: ColorScheme.fromSeed(
              seedColor: primaryColor,
              primary: primaryColor,
              brightness: Brightness.dark,
              surface: darkBackground,
              onSurface: Colors.white,
            ),
            scaffoldBackgroundColor: darkBackground,
            appBarTheme: const AppBarTheme(
              backgroundColor: darkBackground,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            textTheme: const TextTheme(
              bodyLarge: TextStyle(color: Colors.white),
              bodyMedium: TextStyle(color: Colors.white),
              displayLarge: TextStyle(color: Colors.white),
            ),
          ),
          home: Consumer2<AuthService, DeepLinkManager>(
            builder: (context, auth, deepLinks, _) {
              return StreamBuilder(
                stream: auth.authStateChanges,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final isSignedIn = snapshot.hasData &&
                      snapshot.data != null &&
                      !snapshot.data!.isAnonymous;
                  if (deepLinks.pendingInvite != null) {
                    return InviteLandingScreen(
                      invite: deepLinks.pendingInvite!,
                      isSignedIn: isSignedIn,
                    );
                  }
                  if (isSignedIn) {
                    return const MainNavigationScreen();
                  }
                  return const LoginScreen();
                },
              );
            },
          ),
        );
      },
    );
  }
}
