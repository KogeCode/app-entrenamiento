import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_panel/router.dart' show clientDetailRoute;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/auth_gate.dart';

/// Rutas de la app:
///   /               según la sesión: acceso, la app del cliente o, con una
///                   cuenta de entrenador, su lista de clientes
///   /clientes/:id   ficha del cliente, la misma que en el panel web (solo
///                   para entrenadores)
///
/// Las pantallas del cliente se abren encima con `Navigator.push`.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) {
      if (state.matchedLocation == '/') return null;
      final session = ref.read(sessionProvider);
      if (session.isLoading) return null;
      return session.value?.isCoach == true ? null : '/';
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const AuthGate(),
        routes: [clientDetailRoute(ref)],
      ),
    ],
  );
});
