import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:material_ui/material_ui.dart';

/// Comentario del entrenador de un ejercicio. Es parte esencial de la pauta:
/// se muestra destacado, con etiqueta y a tamaño normal. Sin comentario no
/// muestra nada.
class CoachComment extends StatelessWidget {
  const CoachComment({super.key, required this.exercise});

  final ExerciseSlot exercise;

  @override
  Widget build(BuildContext context) {
    if (!exercise.hasCoachComment) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Comentario del entrenador',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              exercise.notes.trim(),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Letra de orden del ejercicio («A», «B»…).
class ExerciseBadge extends StatelessWidget {
  const ExerciseBadge({super.key, required this.order});

  final String order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: 'Ejercicio $order',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 29, minHeight: 29),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(7),
        ),
        padding: const EdgeInsets.all(5),
        child: Text(
          order,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}
