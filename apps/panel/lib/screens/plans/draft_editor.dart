import 'package:material_ui/material_ui.dart';

import 'plan_fields.dart';

/// Edición de un borrador de rutina o dieta.
class DraftEditor<T> extends StatefulWidget {
  const DraftEditor({
    super.key,
    required this.label,
    required this.initial,
    required this.validate,
    required this.save,
    required this.publish,
    required this.editor,
    required this.preview,
  });

  final String label;
  final T initial;
  final List<String> Function(T) validate;
  final Future<void> Function(T) save;
  final Future<void> Function(T) publish;
  final Widget Function(T, ValueChanged<T>) editor;
  final ValueChanged<T> preview;

  @override
  State<DraftEditor<T>> createState() => _DraftEditorState<T>();
}

class _DraftEditorState<T> extends State<DraftEditor<T>> {
  late T _value = widget.initial;
  bool _dirty = false;
  bool _busy = false;
  bool _confirmingClose = false;
  String? _message;

  Future<void> _close() async {
    if (_busy || _confirmingClose) return;
    _confirmingClose = true;
    final canLeave = !_dirty || await confirmDiscard(context);
    _confirmingClose = false;
    if (canLeave && mounted) Navigator.of(context).pop(false);
  }

  Future<void> _save() async {
    await _write(() => widget.save(_value), 'Borrador guardado.');
  }

  Future<void> _validate({required bool publishing}) async {
    final problems = widget.validate(_value);
    final plan = widget.label.toLowerCase();
    final ready = problems.isEmpty;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          !ready
              ? 'Revisa la pauta'
              : publishing
              ? 'Publicar ${widget.label.toLowerCase()}'
              : 'Validación',
        ),
        scrollable: true,
        content: Text(
          !ready
              ? problems.map((problem) => '• $problem').join('\n')
              : publishing
              ? 'La nueva pauta aparecerá en la app del cliente.'
              : 'La $plan se puede publicar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(ready && publishing ? 'Cancelar' : 'Cerrar'),
          ),
          if (ready && publishing)
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirmar publicación'),
            ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final published = await _write(
      () => widget.publish(_value),
      'Pauta publicada.',
    );
    if (mounted && published) Navigator.of(context).pop(true);
  }

  Future<bool> _write(Future<void> Function() action, String success) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
      if (!mounted) return false;
      setState(() {
        _dirty = false;
        _message = success;
      });
      return true;
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'No se ha podido completar la operación. Vuelve a intentarlo.',
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<bool>(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _close();
    },
    child: Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _busy ? null : _close),
        title: Text('${widget.label} · Borrador'),
      ),
      body: Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (_dirty) const Text('Cambios sin guardar'),
                  if (_message != null)
                    Text(_message!, semanticsLabel: _message),
                  OutlinedButton(
                    onPressed: _busy ? null : () => widget.preview(_value),
                    child: const Text('Vista móvil'),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => _validate(publishing: false),
                    child: const Text('Validar'),
                  ),
                  OutlinedButton(
                    onPressed: _busy || !_dirty ? null : _save,
                    child: const Text('Guardar borrador'),
                  ),
                  FilledButton(
                    onPressed: _busy ? null : () => _validate(publishing: true),
                    child: const Text('Publicar'),
                  ),
                ],
              ),
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: AbsorbPointer(
              absorbing: _busy,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: widget.editor(
                      _value,
                      (value) => setState(() {
                        _value = value;
                        _dirty = true;
                        _message = null;
                      }),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
