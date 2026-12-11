import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final draftExitGuardProvider = Provider((ref) => DraftExitGuard());

/// Protege el editor cuando la navegación sale de la ficha del cliente.
class DraftExitGuard {
  Future<bool> Function()? confirmExit;
  bool Function()? hasFieldChanges;

  FutureOr<bool> mayLeave() => confirmExit?.call() ?? true;
}

/// Comparte el guard con el formulario abierto dentro del editor.
class DraftExitScope extends InheritedWidget {
  const DraftExitScope({super.key, required this.guard, required super.child});

  final DraftExitGuard? guard;

  static DraftExitGuard? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<DraftExitScope>()?.guard;

  @override
  bool updateShouldNotify(DraftExitScope oldWidget) => guard != oldWidget.guard;
}
