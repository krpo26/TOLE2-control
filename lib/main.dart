import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'providers/appearance_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/survey_provider.dart';
import 'providers/tuc_provider.dart';
import 'screens/auth_gate.dart';
import 'services/background_service.dart';
import 'services/notification_service.dart';
import 'services/screenshot_protection_service.dart';
import 'services/sync_service.dart';
import 'providers/theme_provider.dart';
import 'theme/app_theme.dart';
import 'utils/constants.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Versión antiscreenshots: bloquea capturas y grabación de pantalla
  // para TODOS los usuarios desde el primer instante.
  await ScreenshotProtectionService.enable();
  // Notificaciones (visual + sonido) y tarea en segundo plano. Si algo
  // falla, la app sigue funcionando normal.
  try {
    await NotificationService.instance.init();
  } catch (_) {}
  // Nube compartida (Firebase). Si no se puede iniciar, la app abre igual.
  try {
    await Firebase.initializeApp();
    SyncService.instance; // engancha la subida de cambios
  } catch (_) {}
  await BackgroundService.instance.initializeAndRegister();
  runApp(const TucApp());
}

class TucApp extends StatelessWidget {
  const TucApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => TucProvider()),
        ChangeNotifierProvider(create: (_) => SurveyProvider()),
        ChangeNotifierProvider(create: (_) => AppearanceProvider()..load()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()..load()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, t, _) => MaterialApp(
        title: kAppTitle,
        debugShowCheckedModeBanner: false,
        themeMode: t.mode,
        theme: buildAppTheme(Brightness.light,
            seed: t.seed, fontFamily: t.fontFamily),
        darkTheme: buildAppTheme(Brightness.dark,
            seed: t.seed, fontFamily: t.fontFamily),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(t.scale)),
          child: child ?? const SizedBox.shrink(),
        ),
        locale: const Locale('es'),
        supportedLocales: const [Locale('es'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const AuthGate(),
        ),
      ),
    );
  }
}
