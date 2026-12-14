import 'package:material_ui/material_ui.dart';

/// Ancho por debajo del cual el panel se dispone para el móvil (la app,
/// cuando entra el entrenador, o el navegador del teléfono).
bool isNarrow(BuildContext context) => MediaQuery.sizeOf(context).width < 600;

/// Margen de las páginas: más estrecho en el móvil para ganar ancho.
EdgeInsets pagePadding(BuildContext context) =>
    EdgeInsets.all(isNarrow(context) ? 12 : 24);
