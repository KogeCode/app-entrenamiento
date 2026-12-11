import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// TODO(semana 3): registro de series y comparación con la sesión anterior.
class EntrenoPage extends ConsumerWidget {
  const EntrenoPage({super.key, required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    return AsyncView(
      value: ref.watch(activeRoutineProvider(clientId)),
      builder: (version) =>
          RoutineView(routine: version?.content, today: today),
    );
  }
}
