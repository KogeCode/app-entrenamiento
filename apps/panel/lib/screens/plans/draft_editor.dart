import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:material_ui/material_ui.dart';

import 'draft_exit.dart';
import 'page_unload.dart';
import 'plan_fields.dart';
import '../layout.dart';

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
    this.exitGuard,
    this.newDraft = false,
    this.warnings,
    this.notice,
  });

  final String label;
  final T initial;
  final List<String> Function(T) validate;
  final List<String> Function(T)? warnings;
  final String? notice;
  final Future<void> Function(T) save;
  final Future<void> Function(T, PlanPublicationStamp?) publish;
  final Widget Function(T, ValueChanged<T>) editor;
  final ValueChanged<T> preview;
  final DraftExitGuard? exitGuard;
  final bool newDraft;

  @override
  State<DraftEditor<T>> createState() => _DraftEditorState<T>();
}

class _DraftEditorState<T> extends State<DraftEditor<T>> {
  late T _value = widget.initial;
  bool _dirty = false;
  late bool _hasSavedDraft = !widget.newDraft;
  bool _busy = false;
  Future<bool>? _exitDecision;
  String? _message;
  late final void Function() _stopListening;

  bool get _hasChanges =>
      _dirty || widget.exitGuard?.hasFieldChanges?.call() == true;

  @override
  void initState() {
    super.initState();
    widget.exitGuard?.confirmExit = _mayClose;
    _stopListening = listenForPageUnload(() => _hasChanges);
  }

  @override
  void dispose() {
    _stopListening();
    if (widget.exitGuard?.confirmExit == _mayClose) {
      widget.exitGuard!.confirmExit = null;
    }
    super.dispose();
  }

  Future<bool> _mayClose() async {
    if (_busy || !mounted) return false;
    if (!_hasChanges) return true;
    final pending = _exitDecision;
    if (pending != null) return pending;
    final decision = _exitDecision = confirmDiscard(context);
    try {
      return await decision;
    } finally {
      _exitDecision = null;
    }
  }

  Future<void> _close() async {
    if (_exitDecision != null) return;
    final canLeave = await _mayClose();
    if (canLeave && mounted) Navigator.of(context).pop(false);
  }

  Future<void> _save() async {
    await _write(
      () async {
        await widget.save(_value);
        return true;
      },
      'Borrador guardado.',
      'No se ha podido guardar el borrador.',
    );
  }

  Future<void> _validate({required bool publishing}) async {
    final problems = widget.validate(_value);
    final warnings = widget.warnings?.call(_value) ?? const <String>[];
    final plan = widget.label.toLowerCase();
    final ready = problems.isEmpty;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          !ready
              ? 'Revisa la pauta'
              : publishing
              ? 'Publicar $plan'
              : 'Validación',
        ),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!ready) ...[
              Semantics(
                header: true,
                child: Text(
                  'Errores',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              for (final problem in problems) Text('• $problem'),
            ],
            if (warnings.isNotEmpty) ...[
              if (!ready) const SizedBox(height: 16),
              Semantics(
                header: true,
                child: Text(
                  'Avisos',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              for (final warning in warnings) Text(warning),
            ],
            if (ready) ...[
              if (warnings.isNotEmpty) const SizedBox(height: 16),
              Text(
                publishing
                    ? 'La nueva pauta aparecerá en la app del cliente.'
                    : 'La $plan se puede publicar.',
              ),
            ],
          ],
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
      _publish,
      'Pauta publicada.',
      'No se ha podido publicar la pauta.',
    );
    if (mounted && published) Navigator.of(context).pop(true);
  }

  Future<bool> _publish() async {
    PlanPublicationStamp? confirmedActive;
    while (mounted) {
      try {
        await widget.publish(_value, confirmedActive);
        return true;
      } on StalePlanPublication catch (conflict) {
        if (!mounted || !await _confirmStalePublication(conflict)) return false;
        confirmedActive = conflict.active;
      }
    }
    return false;
  }

  Future<bool> _confirmStalePublication(StalePlanPublication conflict) async {
    final base = switch (conflict) {
      StalePlanPublication(baseNumber: final number?) =>
        'de la versión $number',
      StalePlanPublication(basedOn: null) => 'de un plan sin versión previa',
      _ => 'de una versión anterior',
    };
    final active = switch (conflict) {
      StalePlanPublication(activeNumber: final number?) =>
        'la vigente es la $number',
      StalePlanPublication(active: (versionId: null, publishedAt: _)) =>
        'ahora no hay una versión vigente',
      _ => 'ahora hay otra versión vigente',
    };
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('La versión vigente ha cambiado'),
            content: Text(
              'Este borrador parte $base; $active. '
              'Si publicas, el borrador pasará a ser la versión vigente.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Publicar de todos modos'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<bool> _write(
    Future<bool> Function() action,
    String success,
    String error,
  ) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (!await action() || !mounted) return false;
      setState(() {
        _dirty = false;
        _hasSavedDraft = true;
        _message = success;
      });
      return true;
    } catch (_) {
      if (mounted) {
        setState(() => _message = '$error Vuelve a intentarlo.');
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
                    onPressed: _busy || (_hasSavedDraft && !_dirty)
                        ? null
                        : _save,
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
          if (widget.notice case final notice?)
            Material(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(notice),
              ),
            ),
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: AbsorbPointer(
              absorbing: _busy,
              child: SingleChildScrollView(
                padding: pagePadding(context),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: DraftExitScope(
                      guard: widget.exitGuard,
                      child: Builder(
                        builder: (_) => widget.editor(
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
            ),
          ),
        ],
      ),
    ),
  );
}
