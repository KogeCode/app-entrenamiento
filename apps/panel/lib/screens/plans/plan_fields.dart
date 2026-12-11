import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:material_ui/material_ui.dart';

import 'draft_exit.dart';

typedef _FieldBuilder = Widget Function(ValueChanged<Object?> onChanged);

class PlanField {
  PlanField.text(this.label, String value, {String? hint, int lines = 1})
    : initial = value,
      _build = ((onChanged) => TextFormField(
        initialValue: value,
        onChanged: onChanged,
        maxLines: lines,
        decoration: InputDecoration(labelText: label, helperText: hint),
      ));

  PlanField.toggle(this.label, bool value)
    : initial = value,
      _build = ((onChanged) => FormField<bool>(
        initialValue: value,
        builder: (state) => SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          value: state.value!,
          onChanged: (value) {
            state.didChange(value);
            onChanged(value);
          },
        ),
      ));

  static PlanField choice<T>(String label, T value, Map<T, String> options) =>
      PlanField._(
        label,
        value,
        (onChanged) => DropdownButtonFormField<T>(
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [
            for (final option in options.entries)
              DropdownMenuItem(value: option.key, child: Text(option.value)),
          ],
          onChanged: onChanged,
        ),
      );

  const PlanField._(this.label, this.initial, this._build);

  final String label;
  final Object? initial;
  final _FieldBuilder _build;
}

class PlanValues {
  const PlanValues(this.values);

  final Map<String, Object?> values;

  T get<T>(String label) => values[label] as T;

  String text(String label) => get<String>(label).trim();

  String? optional(String label) {
    final value = text(label);
    return value.isEmpty ? null : value;
  }

  String requiredText(String label) =>
      optional(label) ?? (throw FormatException('Completa «$label».'));

  int? integer(String label) => _parse(label, PlanInput.integer);
  double? amount(String label) => _parse(label, PlanInput.decimal);
  LocalDate? date(String label) => _parse(label, PlanInput.date);

  T _parse<T>(String label, T Function(String) parse) {
    try {
      return parse(text(label));
    } on FormatException catch (error) {
      throw FormatException('$label. ${error.message}');
    }
  }
}

Future<T?> editFields<T>(
  BuildContext context,
  String title,
  List<PlanField> fields,
  T Function(PlanValues) apply,
) {
  final exitGuard = DraftExitScope.of(context);
  return showDialog<T>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _FieldDialog(
      title: title,
      fields: fields,
      apply: apply,
      exitGuard: exitGuard,
    ),
  );
}

class _FieldDialog<T> extends StatefulWidget {
  const _FieldDialog({
    required this.title,
    required this.fields,
    required this.apply,
    required this.exitGuard,
  });

  final String title;
  final List<PlanField> fields;
  final T Function(PlanValues) apply;
  final DraftExitGuard? exitGuard;

  @override
  State<_FieldDialog<T>> createState() => _FieldDialogState<T>();
}

class _FieldDialogState<T> extends State<_FieldDialog<T>> {
  late final _values = {
    for (final field in widget.fields) field.label: field.initial,
  };
  String? _error;

  bool get _dirty => widget.fields.any((f) => _values[f.label] != f.initial);

  bool _hasChanges() => _dirty;

  @override
  void initState() {
    super.initState();
    widget.exitGuard?.hasFieldChanges = _hasChanges;
  }

  @override
  void dispose() {
    if (widget.exitGuard?.hasFieldChanges == _hasChanges) {
      widget.exitGuard!.hasFieldChanges = null;
    }
    super.dispose();
  }

  Future<void> _cancel() async {
    if (_dirty && !await confirmDiscard(context)) return;
    if (mounted) Navigator.of(context).pop();
  }

  void _apply() {
    try {
      Navigator.of(context).pop(widget.apply(PlanValues(_values)));
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<T>(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _cancel();
    },
    child: AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final field in widget.fields)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: field._build((value) => _values[field.label] = value),
              ),
          ],
        ),
      ),
      actions: [
        if (_error case final error?)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        TextButton(onPressed: _cancel, child: const Text('Cancelar')),
        FilledButton(onPressed: _apply, child: const Text('Aplicar')),
      ],
    ),
  );
}

Future<bool> confirmDiscard(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cambios sin guardar'),
        content: const Text('Si sales ahora, perderás los últimos cambios.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Seguir editando'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Descartar cambios'),
          ),
        ],
      ),
    ) ??
    false;

/// Sustituye una fila del formulario o la elimina cuando el valor es nulo.
List<T> replaceRow<T>(List<T> items, int index, T? value) => [
  for (final (i, item) in items.indexed)
    if (i != index) item else ?value,
];

class EditRow extends StatelessWidget {
  const EditRow({
    super.key,
    required this.title,
    this.subtitle,
    this.onEdit,
    this.onDelete,
    this.onUp,
    this.onDown,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    onTap: onEdit,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onUp != null)
          IconButton(
            onPressed: onUp,
            tooltip: 'Subir',
            icon: const Icon(Icons.arrow_upward),
          ),
        if (onDown != null)
          IconButton(
            onPressed: onDown,
            tooltip: 'Bajar',
            icon: const Icon(Icons.arrow_downward),
          ),
        if (onEdit != null)
          IconButton(
            onPressed: onEdit,
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_outlined),
          ),
        if (onDelete != null)
          IconButton(
            onPressed: onDelete,
            tooltip: 'Eliminar',
            icon: const Icon(Icons.delete_outline),
          ),
      ],
    ),
  );
}
