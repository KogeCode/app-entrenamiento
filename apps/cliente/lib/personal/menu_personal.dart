import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'modo_personal.dart';
import 'plan_personal.dart';

/// Menú del modo personal: importar el plan y la copia de seguridad.
class MenuPersonal extends ConsumerWidget {
  const MenuPersonal({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<String>(
    tooltip: 'Plan y copia de seguridad',
    icon: const Icon(Icons.more_vert_rounded),
    onSelected: (accion) => switch (accion) {
      'importar' => importarPlanDesdeArchivo(context, ref),
      'copia' => hacerCopia(context, ref),
      _ => restaurarCopia(context, ref),
    },
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'importar', child: Text('Importar plan')),
      PopupMenuItem(value: 'copia', child: Text('Hacer copia de seguridad')),
      PopupMenuItem(value: 'restaurar', child: Text('Restaurar una copia')),
    ],
  );
}

void _aviso(ScaffoldMessengerState avisos, String texto) => avisos
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(texto)));

Future<void> _error(BuildContext context, String titulo, String texto) async {
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(titulo),
      content: SingleChildScrollView(child: Text(texto)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}

String _mensaje(Object e) => e is FormatException ? e.message : '$e';

Future<void> importarPlanDesdeArchivo(
  BuildContext context,
  WidgetRef ref,
) async {
  // El botón puede desaparecer al importar (la pantalla vacía da paso al
  // plan): el aviso se toma antes.
  final avisos = ScaffoldMessenger.of(context);
  final almacen = ref.read(almacenLocalProvider);
  final String? contenido;
  try {
    contenido = await ref.read(accionesArchivoProvider).elegir();
  } on Object catch (e) {
    if (context.mounted) {
      await _error(context, 'No se ha podido abrir el archivo', '$e');
    }
    return;
  }
  if (contenido == null) return;
  try {
    final plan = PlanPersonal.leer(contenido);
    final r = await importarPlan(almacen, plan);
    _aviso(avisos, switch ((r.rutinaNueva, r.dietaNueva)) {
      (true, true) => 'Rutina y dieta actualizadas.',
      (true, false) => 'Rutina actualizada.',
      (false, true) => 'Dieta actualizada.',
      (false, false) => 'Ya tenías este plan: no ha cambiado nada.',
    });
  } on Object catch (e) {
    if (context.mounted) {
      await _error(context, 'No se ha importado el plan', _mensaje(e));
    }
  }
}

Future<void> hacerCopia(BuildContext context, WidgetRef ref) async {
  final almacen = ref.read(almacenLocalProvider);
  final hoy = LocalDate.fromDateTime(DateTime.now());
  try {
    await almacen.guardado;
    await ref
        .read(accionesArchivoProvider)
        .compartir('entrenamiento-copia-$hoy.json', almacen.exportar());
  } on Object catch (e) {
    if (context.mounted) {
      await _error(context, 'No se ha podido hacer la copia', '$e');
    }
  }
}

Future<void> restaurarCopia(BuildContext context, WidgetRef ref) async {
  final avisos = ScaffoldMessenger.of(context);
  final almacen = ref.read(almacenLocalProvider);
  final acciones = ref.read(accionesArchivoProvider);
  final seguro = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('¿Restaurar una copia?'),
      content: const Text(
        'Se sustituyen tu plan y todos tus registros por los de la copia. '
        'Lo que hayas anotado después de hacerla se pierde.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Elegir la copia'),
        ),
      ],
    ),
  );
  if (seguro != true || !context.mounted) return;
  try {
    final contenido = await acciones.elegir();
    if (contenido == null) return;
    await almacen.restaurar(contenido);
    _aviso(avisos, 'Copia restaurada.');
  } on Object catch (e) {
    if (context.mounted) {
      await _error(context, 'No se ha restaurado la copia', _mensaje(e));
    }
  }
}

/// Sin rutina o sin dieta en el modo personal: cómo importarla.
class SinPlanPersonal extends ConsumerWidget {
  const SinPlanPersonal({super.key, required this.que});

  final String que;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Todavía no has importado tu $que.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => importarPlanDesdeArchivo(context, ref),
            icon: const Icon(Icons.file_open_outlined),
            label: const Text('Importar plan'),
          ),
        ],
      ),
    ),
  );
}
