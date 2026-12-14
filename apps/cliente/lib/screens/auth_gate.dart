import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:entrenamiento_ui/entrenamiento_ui.dart';

import 'consent_page.dart';
import 'home_shell.dart';
import 'login_page.dart';

/// Decide qué ver según la sesión: inicio de sesión, la app o un aviso si la
/// cuenta no es de cliente.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return session.when(
      loading: () => const LoadingScreen(),
      error: (e, _) =>
          MessageScreen(message: 'No se ha podido comprobar la sesión.\n$e'),
      data: (s) {
        if (s == null) return const LoginPage();
        if (!s.isClient) {
          return MessageScreen(
            message: s.isCoach
                ? 'Esta es la app de clientes. Usa el panel del entrenador en el ordenador.'
                : 'Tu cuenta todavía no tiene acceso. Habla con tu entrenador.',
            action: TextButton(
              onPressed: () => ref.read(authRepositoryProvider).signOut(),
              child: const Text('Cerrar sesión'),
            ),
          );
        }
        return _ActivatedClient(clientId: s.uid);
      },
    );
  }
}

/// Confirma la activación la primera vez que entra un cliente invitado.
class _ActivatedClient extends ConsumerStatefulWidget {
  const _ActivatedClient({required this.clientId});

  final String clientId;

  @override
  ConsumerState<_ActivatedClient> createState() => _ActivatedClientState();
}

class _ActivatedClientState extends ConsumerState<_ActivatedClient> {
  bool _requested = false;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(clientProfileProvider(widget.clientId)).value;
    if (profile?.status == ClientStatus.invited && !_requested) {
      _requested = true;
      ref.read(authRepositoryProvider).confirmActivation().catchError((_) {
        // Se reintentará en el próximo inicio; no bloquea el uso de la app.
        _requested = false;
      });
    }
    return ConsentGate(
      clientId: widget.clientId,
      child: HomeShell(
        key: ValueKey(widget.clientId),
        clientId: widget.clientId,
      ),
    );
  }
}
