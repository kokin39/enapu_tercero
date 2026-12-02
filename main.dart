import 'package:flutter/material.dart';
import 'services/supabase_service.dart';
import 'theme/animaciones.dart';
import 'screens/empresas_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Terceros Enapu',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4F46E5),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        cardTheme: const CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
        ),
        // Snackbars flotantes con entrada suave desde abajo.
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          elevation: 4,
          showCloseIcon: true,
        ),
        // Diálogos con esquinas suaves y sombra sutil.
        dialogTheme: const DialogThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20)),
          ),
          elevation: 4,
        ),
        // Transición de rutas Material por defecto (la de la app
        // usa `rutaPremium`, ésta cubre los diálogos y rutas heredadas).
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
            TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
            TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
            TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          },
        ),
      ),
      home: const IngresoWrapper(),
    );
  }
}

/// Wrapper que inicializa Supabase antes de mostrar la pantalla de empresas.
class IngresoWrapper extends StatefulWidget {
  const IngresoWrapper({super.key});

  @override
  State<IngresoWrapper> createState() => _IngresoWrapperState();
}

class _IngresoWrapperState extends State<IngresoWrapper> {
  bool _inicializando = true;
  String? _errorInit;

  @override
  void initState() {
    super.initState();
    _inicializarSupabase();
  }

  Future<void> _inicializarSupabase() async {
    try {
      await SupabaseService().init();
      if (mounted) setState(() => _inicializando = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _inicializando = false;
          _errorInit = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_inicializando) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Conectando con Supabase...'),
            ],
          ).entrar(context),
        ),
      );
    }

    if (_errorInit != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                'Error al conectar con Supabase',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  _errorInit!,
                  style: TextStyle(color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Revisá que supabaseUrl y supabasePublishableKey estén correctos en lib/services/supabase_service.dart',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.orange),
              ),
            ],
          ).entrar(context),
        ),
      );
    }

    return const EmpresasScreen();
  }
}
