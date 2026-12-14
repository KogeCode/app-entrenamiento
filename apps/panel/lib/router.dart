import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/client_detail_page.dart';
import 'screens/clients_page.dart';
import 'screens/login_page.dart';
import 'screens/plans/draft_exit.dart';

/// Rutas del panel:
///   /entrar          inicio de sesión
///   /                lista de clientes
///   /clientes/:id    ficha del cliente
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      if (session.isLoading) return null;
      final signedIn = session.value != null;
      final atLogin = state.matchedLocation == '/entrar';
      if (!signedIn) return atLogin ? null : '/entrar';
      return atLogin ? '/' : null;
    },
    routes: [
      GoRoute(path: '/entrar', builder: (_, _) => const LoginPage()),
      GoRoute(
        path: '/',
        builder: (_, _) => const ClientsPage(),
        routes: [clientDetailRoute(ref)],
      ),
    ],
  );
});

/// Ficha del cliente (`clientes/:id`, debajo de `/`). La comparten el panel
/// web y la app móvil, donde el entrenador entra con su cuenta. Al salir con
/// un borrador sin guardar se pide confirmación, salvo si se cerró la sesión.
GoRoute clientDetailRoute(Ref ref) => GoRoute(
  path: 'clientes/:id',
  onExit: (_, _) => ref.read(sessionProvider).value == null
      ? true
      : ref.read(draftExitGuardProvider).mayLeave(),
  builder: (_, state) =>
      ClientDetailPage(clientId: state.pathParameters['id']!),
);
