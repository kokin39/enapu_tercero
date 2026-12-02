/// Fuente única de verdad de las animaciones de la app.
///
/// Reglas de diseño "premium" aplicadas acá:
/// * Duración de entrada 250-450 ms, salida siempre más rápida.
/// * Curva de entrada `easeOutCubic` (desacelera al llegar),
///   curva de salida `easeInCubic` (acelera al irse).
/// * Stagger de 60 ms entre ítems, tope de 10 ítems animados.
/// * Desplazamiento corto (12% del alto) y escala sutil (0.97).
/// * Se respeta `MediaQuery.disableAnimations` ("reducir movimiento").
library;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// Duración de la entrada (fade + slide + scale).
const Duration kDuracionEntrada = Duration(milliseconds: 400);

/// Duración de salida ("kill"): más rápida que la entrada.
const Duration kDuracionSalida = Duration(milliseconds: 260);

/// Duración de las transiciones de ruta.
const Duration kDuracionRuta = Duration(milliseconds: 320);

/// Retardo entre ítems consecutivos de una lista.
const Duration kStagger = Duration(milliseconds: 60);

/// Cantidad máxima de ítems con stagger. El resto entra al mismo tiempo
/// para que el ítem 50 no tenga que esperar 3 segundos.
const int kMaxStagger = 10;

/// Curva de entrada / salida.
const Curve kCurvaEntrada = Curves.easeOutCubic;
const Curve kCurvaSalida = Curves.easeInCubic;

/// Desplazamiento de entrada, como fracción del alto del ítem.
const double kDesplazamientoEntrada = 0.12;

/// Desplazamiento lateral del kill, como fracción del ancho del ítem.
const double kDesplazamientoKill = -0.05;

/// Escala inicial de la entrada y mínima del kill.
const Offset kEscalaEntrada = Offset(0.97, 0.97);
const Offset kEscalaKill = Offset(0.96, 0.96);

/// Indica si la persona activó "reducir movimiento" en el sistema.
/// Si es así, todas las animaciones se saltean (accesibilidad).
bool sinAnimaciones(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);

extension AnimacionesLista on Widget {
  /// Entrada escalonada para un ítem de lista.
  ///
  /// [index] define el retardo (`index * kStagger`), con tope en
  /// [kMaxStagger] para no penalizar listas largas.
  Widget entrarLista(BuildContext context, {required int index}) {
    if (sinAnimaciones(context)) return this;
    final retardo =
        (index < 0 ? 0 : (index > kMaxStagger ? kMaxStagger : index)) *
            kStagger.inMilliseconds;
    return animate(delay: retardo.ms)
        .fadeIn(duration: kDuracionEntrada, curve: kCurvaEntrada)
        .slideY(
          begin: kDesplazamientoEntrada,
          end: 0,
          duration: kDuracionEntrada,
          curve: kCurvaEntrada,
        )
        .scale(begin: kEscalaEntrada, duration: kDuracionEntrada, curve: kCurvaEntrada);
  }

  /// Entrada simple (sin stagger) para FAB, títulos, estados, etc.
  Widget entrar(
    BuildContext context, {
    Duration delay = Duration.zero,
    double desplazamiento = 0.08,
    Duration duracion = kDuracionEntrada,
  }) {
    if (sinAnimaciones(context)) return this;
    return animate(delay: delay)
        .fadeIn(duration: duracion, curve: kCurvaEntrada)
        .slideY(
          begin: desplazamiento,
          end: 0,
          duration: duracion,
          curve: kCurvaEntrada,
        );
  }
}

/// "Kill": el ítem se desvanece, se encoge y se corre a la izquierda
/// antes de desaparecer de la lista (misma dirección que el swipe).
extension AnimacionKill on Widget {
  /// Usar con `target`: en `true` anima hacia el estado muerto (t=0),
  /// en `false` vuelve al estado vivo (t=1).
  Widget matar({required bool muriendo}) => animate(target: muriendo ? 0 : 1)
      .fadeIn(duration: kDuracionSalida, curve: kCurvaSalida)
      .slideX(
        begin: kDesplazamientoKill,
        end: 0,
        duration: kDuracionSalida,
        curve: kCurvaSalida,
      )
      .scale(begin: kEscalaKill, duration: kDuracionSalida, curve: kCurvaSalida);
}

/// Transición de ruta premium: fade + slide vertical de ~24 px.
///
/// Reemplaza al `MaterialPageRoute` plano. No cambia la navegación,
/// sólo su apariencia:
///
/// ```dart
/// Navigator.push(context, rutaPremium(const AlgunaPantalla()));
/// ```
PageRouteBuilder<T> rutaPremium<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: kDuracionRuta,
      reverseTransitionDuration: kDuracionSalida,
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (sinAnimaciones(context)) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: kCurvaEntrada,
          reverseCurve: kCurvaSalida,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
