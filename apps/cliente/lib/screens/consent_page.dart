import 'dart:async';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'privacy_page.dart';

/// Texto del consentimiento, compartido por la pantalla de aceptación y la
/// de privacidad.
class ConsentText extends StatelessWidget {
  const ConsentText({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final s in [
          ...consentSections,
          if (consentControllerDetails.isNotEmpty)
            const ConsentSection(
              'Responsable del tratamiento',
              consentControllerDetails,
            ),
        ]) ...[
          Text(s.title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(s.body, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}

/// Se muestra antes de usar la app mientras el cliente no haya aceptado la
/// versión vigente del consentimiento. Las reglas de Firestore y Storage
/// rechazan sus registros y fotos sin él.
class ConsentPage extends ConsumerStatefulWidget {
  const ConsentPage({super.key, required this.clientId, this.renewal = false});

  final String clientId;

  /// Ya aceptó una versión anterior y el texto ha cambiado.
  final bool renewal;

  @override
  ConsumerState<ConsentPage> createState() => _ConsentPageState();
}

class _ConsentPageState extends ConsumerState<ConsentPage> {
  bool _checked = false;

  void _accept() {
    final messenger = ScaffoldMessenger.of(context);
    // La ficha se actualiza en local al momento y la app se abre; sin
    // conexión se envía al recuperarla.
    unawaited(
      ref
          .read(clientRepositoryProvider)
          .acceptConsent(widget.clientId, currentConsentVersion)
          .catchError((Object e) {
            messenger.showSnackBar(
              SnackBar(content: Text('No se ha podido guardar: $e')),
            );
          }),
    );
  }

  Future<void> _decline() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Sin consentimiento no se puede usar la app'),
      content: const Text(
        'La app guarda datos de salud, así que necesita tu consentimiento '
        'explícito. Puedes cerrar sesión y pensarlo, o borrar tu cuenta.',
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            openDeleteAccount(context, clientId: widget.clientId);
          },
          child: const Text('Borrar mi cuenta'),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            ref.read(authRepositoryProvider).signOut();
          },
          child: const Text('Cerrar sesión'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Volver'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Tus datos')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.renewal
                              ? 'Hemos actualizado cómo tratamos tus datos. '
                                    'Léelo y vuelve a aceptarlo para seguir.'
                              : 'Antes de empezar, lee cómo se tratan tus '
                                    'datos.',
                          style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 18),
                        const ConsentText(),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CheckboxListTile(
                        value: _checked,
                        onChanged: (v) => setState(() => _checked = v!),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        title: const Text(consentCheckboxLabel),
                      ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: _checked ? _accept : null,
                        child: const Text('Aceptar y continuar'),
                      ),
                      TextButton(
                        onPressed: _decline,
                        child: const Text('No acepto'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Muestra la pantalla de consentimiento si hace falta; si no, la app.
class ConsentGate extends ConsumerWidget {
  const ConsentGate({super.key, required this.clientId, required this.child});

  final String clientId;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(clientProfileProvider(clientId));
    return switch (profile) {
      AsyncValue(value: final p?) when p.needsConsent => ConsentPage(
        clientId: clientId,
        renewal: p.consentVersion != null && p.consentVersion! > 0,
      ),
      AsyncValue(value: _?) => child,
      AsyncValue(isLoading: true) => const LoadingScreen(),
      // Sin ficha (o sin poder leerla) se deja pasar: las reglas impiden
      // guardar nada sin consentimiento.
      _ => child,
    };
  }
}
