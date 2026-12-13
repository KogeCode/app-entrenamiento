import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Lista de clientes: buscar, invitar, reenviar activación y dar de baja.
class ClientsPage extends ConsumerStatefulWidget {
  const ClientsPage({super.key});

  @override
  ConsumerState<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends ConsumerState<ClientsPage> {
  String _query = '';
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider).value;
    if (session == null) return const LoadingScreen();
    if (!session.isCoach) {
      return MessageScreen(
        message: 'Esta cuenta no es de entrenador.',
        action: TextButton(
          onPressed: () => ref.read(authRepositoryProvider).signOut(),
          child: const Text('Cerrar sesión'),
        ),
      );
    }
    final narrow = MediaQuery.sizeOf(context).width < 600;
    void signOut() => ref.read(authRepositoryProvider).signOut();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clientes'),
        actions: [
          if (narrow)
            IconButton(
              tooltip: 'Cerrar sesión (${session.email})',
              onPressed: signOut,
              icon: const Icon(Icons.logout),
            )
          else
            TextButton(
              onPressed: signOut,
              child: Text('Cerrar sesión (${session.email})'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: AsyncView(
        value: ref.watch(coachClientsProvider(session.uid)),
        builder: (clients) {
          final q = _query.toLowerCase();
          final visible = clients
              .where((c) => _showArchived || c.status != ClientStatus.archived)
              .where(
                (c) =>
                    q.isEmpty ||
                    c.displayName.toLowerCase().contains(q) ||
                    c.email.toLowerCase().contains(q),
              )
              .toList();
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  narrow ? 16 : 24,
                  12,
                  narrow ? 16 : 24,
                  24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: narrow ? double.infinity : 320,
                          child: TextField(
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search),
                              hintText: 'Buscar por nombre o correo',
                            ),
                            onChanged: (v) => setState(() => _query = v),
                          ),
                        ),
                        FilterChip(
                          label: const Text('Mostrar bajas'),
                          selected: _showArchived,
                          onSelected: (v) => setState(() => _showArchived = v),
                        ),
                        FilledButton.icon(
                          onPressed: () => showDialog<void>(
                            context: context,
                            builder: (_) => const InviteDialog(),
                          ),
                          icon: const Icon(Icons.person_add_outlined),
                          label: const Text('Invitar cliente'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Expanded(
                      child: visible.isEmpty
                          ? Center(
                              child: Text(
                                clients.isEmpty
                                    ? 'Aún no tienes clientes. Invita al primero.'
                                    : 'Ningún cliente coincide con la búsqueda.',
                              ),
                            )
                          : ListView.separated(
                              itemCount: visible.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, i) => Card(
                                clipBehavior: Clip.antiAlias,
                                child: _ClientRow(client: visible[i]),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ClientRow extends ConsumerWidget {
  const _ClientRow({required this.client});

  final ClientProfile client;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nameStyle = Theme.of(context).textTheme.titleMedium;
    final today = ref.watch(todayProvider);
    final checkIns = ref.watch(checkInsProvider(client.id)).value ?? const [];
    final lastWeek = today.weekStart.addDays(-7);
    final logs =
        ref.watch(recentDailyLogsProvider(client.id)).value ?? const [];
    final state = checkInStateFor(
      lastWeek,
      checkIns.where((c) => c.weekStart == lastWeek).firstOrNull,
      today,
      vacationWeek: WeekSummary.compute(lastWeek, logs).isVacation,
    );
    final pendingReview = checkIns
        .where((c) => c.status == CheckInStatus.submitted)
        .length;
    final lastPlan = client.lastPlanPublishedAt;
    final planText = lastPlan == null
        ? 'Sin pauta'
        : 'Pauta: ${shortDate(lastPlan.toLocal())}';
    final missed =
        client.status == ClientStatus.active && state == CheckInState.missed;
    if (MediaQuery.sizeOf(context).width < 600) {
      // En el móvil, los avisos van debajo del nombre.
      return ListTile(
        onTap: () => context.go('/clientes/${client.id}'),
        title: Text(client.displayName, style: nameStyle),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(client.email),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusChip(status: client.status),
                if (pendingReview > 0)
                  Chip(label: Text('$pendingReview por revisar')),
                if (missed) const Chip(label: Text('Control no enviado')),
                Text(planText),
              ],
            ),
          ],
        ),
        trailing: _ClientMenu(client: client),
      );
    }
    return ListTile(
      onTap: () => context.go('/clientes/${client.id}'),
      title: Text(client.displayName, style: nameStyle),
      subtitle: Text(client.email),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (pendingReview > 0)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Chip(label: Text('$pendingReview por revisar')),
            ),
          if (missed)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Chip(label: Text('Control no enviado')),
            ),
          SizedBox(width: 150, child: Text(planText, textAlign: TextAlign.end)),
          const SizedBox(width: 12),
          StatusChip(status: client.status),
          _ClientMenu(client: client),
        ],
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final ClientStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (label, color) = switch (status) {
      ClientStatus.invited => ('Invitado', scheme.tertiaryContainer),
      ClientStatus.active => ('Activo', scheme.primaryContainer),
      ClientStatus.archived => ('Baja', scheme.surfaceContainerHighest),
    };
    return Chip(
      label: Text(label),
      backgroundColor: color,
      side: BorderSide.none,
    );
  }
}

class _ClientMenu extends ConsumerWidget {
  const _ClientMenu({required this.client});

  final ClientProfile client;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(coachRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);

    Future<void> run(Future<void> Function() action, String done) async {
      try {
        await action();
        messenger.showSnackBar(SnackBar(content: Text(done)));
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(content: Text(functionsErrorMessage(e))),
        );
      }
    }

    return PopupMenuButton<String>(
      onSelected: (action) async {
        switch (action) {
          case 'resend':
            await run(
              () => repo.resendInvitation(client.email),
              'Enlace de activación reenviado',
            );
          case 'archive':
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text('¿Dar de baja a ${client.displayName}?'),
                content: const Text(
                  'Perderá el acceso a la app. Sus registros se conservan y puedes reactivarlo después.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Dar de baja'),
                  ),
                ],
              ),
            );
            if (ok == true) {
              await run(
                () => repo.setArchived(client.id, archived: true),
                'Cliente dado de baja',
              );
            }
          case 'restore':
            await run(
              () => repo.setArchived(client.id, archived: false),
              'Cliente reactivado',
            );
          case 'delete':
            final ok = await showDialog<bool>(
              context: context,
              builder: (_) => DeleteClientDialog(client: client),
            );
            if (ok == true) {
              await run(
                () => repo.deleteClient(client.id),
                'Cliente y datos borrados',
              );
            }
        }
      },
      itemBuilder: (_) => [
        if (client.status == ClientStatus.invited)
          const PopupMenuItem(
            value: 'resend',
            child: Text('Reenviar enlace de activación'),
          ),
        if (client.status != ClientStatus.archived)
          const PopupMenuItem(value: 'archive', child: Text('Dar de baja')),
        if (client.status == ClientStatus.archived) ...[
          const PopupMenuItem(value: 'restore', child: Text('Reactivar')),
          const PopupMenuItem(
            value: 'delete',
            child: Text('Borrar cliente y sus datos'),
          ),
        ],
      ],
    );
  }
}

/// Confirmación del borrado definitivo: hay que escribir el nombre del
/// cliente. Devuelve `true` si se confirma.
class DeleteClientDialog extends StatefulWidget {
  const DeleteClientDialog({super.key, required this.client});

  final ClientProfile client;

  @override
  State<DeleteClientDialog> createState() => _DeleteClientDialogState();
}

class _DeleteClientDialogState extends State<DeleteClientDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _matches =>
      _name.text.trim().toLowerCase() ==
      widget.client.displayName.trim().toLowerCase();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text('¿Borrar a ${widget.client.displayName}?'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Se borran para siempre su cuenta, sus planes, registros, '
              'entrenos, controles, feedback y fotos de progreso. Úsalo cuando '
              'el cliente pida que se borren sus datos. No se puede deshacer.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText:
                    'Escribe «${widget.client.displayName}» para confirmar',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: _matches ? () => Navigator.pop(context, true) : null,
          child: const Text('Borrar definitivamente'),
        ),
      ],
    );
  }
}

/// Alta de un cliente: crea la cuenta y envía el enlace de activación.
class InviteDialog extends ConsumerStatefulWidget {
  const InviteDialog({super.key});

  @override
  ConsumerState<InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends ConsumerState<InviteDialog> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _invite() async {
    if (_name.text.trim().isEmpty || !_email.text.contains('@')) {
      setState(() => _error = 'Escribe el nombre y un correo válido.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await ref
          .read(coachRepositoryProvider)
          .inviteClient(email: _email.text, displayName: _name.text);
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(content: Text('Invitación enviada a ${_email.text.trim()}')),
      );
    } catch (e) {
      setState(() {
        _busy = false;
        _error = functionsErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Invitar cliente'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _email,
              decoration: const InputDecoration(labelText: 'Correo'),
            ),
            const SizedBox(height: 12),
            const Text(
              'Recibirá un enlace para fijar su contraseña. Después entra en la app con ese correo.',
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _busy ? null : _invite,
          child: const Text('Enviar invitación'),
        ),
      ],
    );
  }
}
