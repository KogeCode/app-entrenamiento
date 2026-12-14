import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../services/photo_queue.dart';
import '../services/step_sync.dart';
import 'consent_page.dart';

Future<void> openPrivacy(BuildContext context, {required String clientId}) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PrivacyPage(clientId: clientId)),
    );

Future<void> openDeleteAccount(
  BuildContext context, {
  required String clientId,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => DeleteAccountPage(clientId: clientId),
  ),
);

/// Qué se guarda, cuándo se aceptó y cómo borrar la cuenta.
class PrivacyPage extends ConsumerWidget {
  const PrivacyPage({super.key, required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(clientProfileProvider(clientId)).value;
    final acceptedAt = profile?.consentAt;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacidad y datos')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  profile?.consentVersion == null
                      ? 'Consentimiento pendiente.'
                      : acceptedAt == null
                      ? 'Consentimiento aceptado (pendiente de enviar).'
                      : 'Consentimiento aceptado el '
                            '${shortDate(acceptedAt.toLocal())}.',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 18),
                const ConsentText(),
                Text(
                  'Sincronización opcional de pasos',
                  style: theme.textTheme.titleSmall,
                ),
                const Text(
                  'Si la activas en Hoy, se leen los últimos siete días y tu entrenador ve los totales diarios. Puedes desconectar en Hoy o retirar el permiso en Salud de Apple o Health Connect. Los totales ya guardados se pueden corregir en Progreso.',
                ),

                const SizedBox(height: 8),
                SectionCard(
                  title: 'Borrar tu cuenta',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Se borran tu cuenta, tus registros, entrenos, '
                        'controles y fotos, y tu entrenador deja de verlos. '
                        'No se puede deshacer.',
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.colorScheme.error,
                        ),
                        onPressed: () =>
                            openDeleteAccount(context, clientId: clientId),
                        icon: const Icon(Icons.delete_forever_outlined),
                        label: const Text('Borrar mi cuenta'),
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

/// Confirmación con contraseña antes de borrar la cuenta.
class DeleteAccountPage extends ConsumerStatefulWidget {
  const DeleteAccountPage({super.key, required this.clientId});

  final String clientId;

  @override
  ConsumerState<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends ConsumerState<DeleteAccountPage> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Escribe tu contraseña');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final queue = ref.read(photoQueueProvider);
    final steps = ref.read(stepSourceProvider);
    final clientId = widget.clientId;
    try {
      await ref.read(authRepositoryProvider).deleteMyAccount(_password.text);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = deleteAccountErrorMessage(e);
        });
      }
      return;
    }
    try {
      await steps?.setEnabled(clientId, false);
    } catch (_) {
      // La preferencia local por UID no da acceso a otra cuenta.
    }
    // Fotos que quedaran en el móvil sin subir.
    await queue.clearForClient(clientId);
    navigator.popUntil((route) => route.isFirst);
    messenger.showSnackBar(
      const SnackBar(content: Text('Tu cuenta y tus datos se han borrado')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Borrar mi cuenta')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Se borrarán para siempre tu cuenta, tus registros de peso '
                  'y pasos, tus entrenos, tus controles semanales y tus fotos '
                  'de progreso. Tu entrenador dejará de verlos.',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 18),
                TextField(
                  key: const Key('deletePassword'),
                  controller: _password,
                  obscureText: true,
                  enabled: !_busy,
                  autofillHints: const [AutofillHints.password],
                  decoration: const InputDecoration(
                    labelText: 'Escribe tu contraseña para confirmar',
                  ),
                  onSubmitted: (_) => _delete(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                  ),
                  onPressed: _busy ? null : _delete,
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Borrar mi cuenta definitivamente'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
