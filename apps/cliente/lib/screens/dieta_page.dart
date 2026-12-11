import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class DietaPage extends ConsumerWidget {
  const DietaPage({super.key, required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final routine = ref.watch(activeRoutineProvider(clientId)).value?.content;
    return AsyncView(
      value: ref.watch(activeDietProvider(clientId)),
      builder: (version) => DietView(
        diet: version?.content,
        isTraining: routine?.isTrainingDay(today) ?? false,
      ),
    );
  }
}
