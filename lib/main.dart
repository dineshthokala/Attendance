import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'providers/attendance_provider.dart';
import 'providers/notification_provider.dart';
import 'screens/auth_screen.dart';
import 'screens/main_screen.dart';

// ── Supabase credentials ──────────────────────────────────────────────────────
// Replace with your project's URL and anon key from:
// Supabase Dashboard → Project Settings → API
const _supabaseUrl = 'https://zohtdtilvsnckuvicwjn.supabase.co';
const _supabaseAnonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InpvaHRkdGlsdnNuY2t1dmljd2puIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQ0NTMyMDUsImV4cCI6MjA5MDAyOTIwNX0.Wt787YP4BPbO9FKsCdMy8-atC39oe8c4VglLuSaCwXg'; // ────

// ── Deep link scheme ──────────────────────────────────────────────────────────
// Must match:
//   1. The intent-filter scheme in AndroidManifest.xml
//   2. The redirect URL added in Supabase Dashboard → Auth → URL Configuration
// Full redirect URL Supabase will use: attendance://login-callback
const _redirectScheme = 'attendance';
const _redirectHost = 'login-callback';
const kRedirectUrl = '$_redirectScheme://$_redirectHost';
// ─────────────────────────────────────────────────────────────────────────────

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: _supabaseUrl,
    anonKey: _supabaseAnonKey,
    // supabase_flutter 2.x intercepts deep links automatically —
    // no authCallbackUrlHostname needed.
  );

  // Timezone must be initialised before NotificationService boots.
  tz.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(const AttendanceApp());
}

class AttendanceApp extends StatelessWidget {
  const AttendanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    final monoBase = GoogleFonts.spaceMonoTextTheme(
      ThemeData.light().textTheme,
    );

    return MaterialApp(
      title: 'Attendance Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF0A0A0A),
          onPrimary: Colors.white,
          surface: Colors.white,
          onSurface: Color(0xFF0A0A0A),
        ),
        textTheme: monoBase.apply(
          bodyColor: const Color(0xFF0A0A0A),
          displayColor: const Color(0xFF0A0A0A),
        ),
      ),
      home: const _AppRoot(),
    );
  }
}

// ── Auth-aware root ───────────────────────────────────────────────────────────
// Listens to Supabase auth state and swaps between AuthScreen and MainScreen.
// AttendanceProvider is scoped here so it only exists while logged in.
class _AppRoot extends StatefulWidget {
  const _AppRoot();

  @override
  State<_AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<_AppRoot> {
  late bool _loggedIn;

  @override
  void initState() {
    super.initState();
    _loggedIn = Supabase.instance.client.auth.currentUser != null;
    Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (mounted) setState(() => _loggedIn = data.session != null);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loggedIn) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AttendanceProvider()),
          ChangeNotifierProvider.value(value: NotificationProvider.instance),
        ],
        child: const MainScreen(),
      );
    }
    return const AuthScreen();
  }
}
