import 'dart:async';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/photo_queue.dart';

enum PhotoSource { camera, gallery }

/// Elige una foto y la deja lista para subir: como mucho 1600 px en el lado
/// largo, JPEG al 80 % y sin EXIF ni GPS. Se sustituye en los tests.
final pickProgressPhotoProvider =
    Provider<Future<ProcessedPhoto?> Function(PhotoSource)>(
      (ref) => (source) async {
        final file = await ImagePicker().pickImage(
          source: source == PhotoSource.camera
              ? ImageSource.camera
              : ImageSource.gallery,
          // Primer recorte en el propio sistema; el definitivo, abajo.
          maxWidth: 2400,
          maxHeight: 2400,
          requestFullMetadata: false,
        );
        if (file == null) return null;
        final bytes = await file.readAsBytes();
        // En otro isolate en el móvil para no congelar la pantalla.
        return compute(processProgressPhoto, bytes);
      },
    );

/// Abre el control de la semana de `weekStart`.
Future<void> openCheckIn(
  BuildContext context, {
  required String clientId,
  required LocalDate weekStart,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => CheckInPage(clientId: clientId, weekStart: weekStart),
  ),
);

/// Control semanal: campos del catálogo del entrenador, sueño, satisfacción,
/// comentarios y hasta cuatro fotos de progreso. Se puede corregir hasta que
/// el entrenador lo revise.
class CheckInPage extends ConsumerWidget {
  const CheckInPage({
    super.key,
    required this.clientId,
    required this.weekStart,
  });

  final String clientId;
  final LocalDate weekStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(clientProfileProvider(clientId));
    final coachId = profile.value?.coachId;
    final fields = coachId == null
        ? null
        : ref.watch(checkInFieldsProvider(coachId));
    final checkIns = ref.watch(checkInsProvider(clientId));
    final title = 'Control · semana del ${weekStart.day}/${weekStart.month}';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: switch ((fields, checkIns)) {
            (AsyncValue(hasError: true, :final error), _) ||
            (_, AsyncValue(hasError: true, :final error)) => MessageScreen(
              message: 'No se ha podido cargar el control.\n$error',
            ),
            (AsyncData(value: final f), AsyncData(value: final list)) =>
              CheckInForm(
                // Si el entrenador lo revisa mientras está abierto, se rehace
                // el formulario en modo lectura.
                key: ValueKey(
                  list
                      .where((c) => c.weekStart == weekStart)
                      .firstOrNull
                      ?.status,
                ),
                clientId: clientId,
                weekStart: weekStart,
                fields: f,
                existing: list
                    .where((c) => c.weekStart == weekStart)
                    .firstOrNull,
              ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      ),
    );
  }
}

/// Foto elegida en el formulario y aún no enviada.
class _NewPhoto {
  _NewPhoto(this.photo, this.processed);
  final CheckInPhoto photo;
  final ProcessedPhoto processed;
}

class CheckInForm extends ConsumerStatefulWidget {
  const CheckInForm({
    super.key,
    required this.clientId,
    required this.weekStart,
    required this.fields,
    this.existing,
  });

  final String clientId;
  final LocalDate weekStart;
  final List<CheckInField> fields;
  final CheckIn? existing;

  @override
  ConsumerState<CheckInForm> createState() => _CheckInFormState();
}

class _CheckInFormState extends ConsumerState<CheckInForm> {
  late final Map<String, String> _answers = {...?widget.existing?.answers};
  late final _sleep = TextEditingController(
    text: switch (widget.existing?.sleepHours) {
      final h? => decimal(h),
      null => '',
    },
  );
  late final _satisfaction = TextEditingController(
    text: widget.existing?.satisfaction ?? '',
  );
  late final _comments = TextEditingController(
    text: widget.existing?.comments ?? '',
  );

  /// Pose → foto actual del formulario (guardada o nueva). Ausente = sin foto.
  late final Map<PhotoPose, CheckInPhoto> _photos = {
    for (final p in widget.existing?.photos ?? const <CheckInPhoto>[])
      p.pose: p,
  };
  final _newPhotos = <String, _NewPhoto>{};
  final _busyPoses = <PhotoPose>{};
  Set<String> _missing = {};
  String? _error;

  bool get _readOnly =>
      widget.existing != null && !widget.existing!.editableByClient;

  @override
  void dispose() {
    _sleep.dispose();
    _satisfaction.dispose();
    _comments.dispose();
    super.dispose();
  }

  Future<void> _pick(PhotoPose pose) async {
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Hacer foto'),
              onTap: () => Navigator.pop(context, PhotoSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(context, PhotoSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    setState(() => _busyPoses.add(pose));
    try {
      final processed = await ref.read(pickProgressPhotoProvider)(source);
      if (processed == null || !mounted) return;
      final id = newCheckInPhotoId();
      final photo = CheckInPhoto(
        id: id,
        pose: pose,
        path: checkInPhotoPath(widget.clientId, widget.weekStart, id),
        width: processed.width,
        height: processed.height,
        takenAt: DateTime.now(),
      );
      setState(() {
        final previous = _photos[pose];
        if (previous != null) _newPhotos.remove(previous.path);
        _photos[pose] = photo;
        _newPhotos[photo.path] = _NewPhoto(photo, processed);
      });
    } on FormatException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ese archivo no es una imagen válida')),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se ha podido usar la foto: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyPoses.remove(pose));
    }
  }

  void _remove(PhotoPose pose) => setState(() {
    final removed = _photos.remove(pose);
    if (removed != null) _newPhotos.remove(removed.path);
  });

  void _submit() {
    final sleepText = _sleep.text.trim().replaceAll(',', '.');
    final sleep = sleepText.isEmpty ? null : double.tryParse(sleepText);
    if (sleepText.isNotEmpty && sleep == null) {
      setState(() => _error = 'Escribe las horas de sueño, por ejemplo 7,5');
      return;
    }
    final routine = ref.read(activeRoutineProvider(widget.clientId)).value;
    final checkIn = CheckIn(
      weekStart: widget.weekStart,
      answers: {for (final f in widget.fields) f.id: ?_answers[f.id]},
      status: CheckInStatus.submitted,
      blockWeek: routine?.content.blockWeekFor(widget.weekStart),
      sleepHours: sleep,
      satisfaction: _satisfaction.text.trim(),
      comments: _comments.text.trim(),
      photos: [for (final pose in PhotoPose.values) ?_photos[pose]],
    );
    final missing = checkIn.validate(widget.fields);
    if (missing.isNotEmpty) {
      setState(() {
        _missing = missing.toSet();
        _error = missing.contains('sleepHours')
            ? 'Las horas de sueño van de 0 a 24'
            : 'Responde todas las preguntas marcadas';
      });
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final queue = ref.read(photoQueueProvider);
    // Primero el control (queda en la caché sin conexión) y después las
    // fotos: las reglas de Storage exigen que el control esté en el servidor,
    // y la cola reintenta hasta que lo está.
    ref
        .read(clientRepositoryProvider)
        .submitCheckIn(widget.clientId, checkIn)
        .catchError((Object e) {
          messenger.showSnackBar(
            SnackBar(content: Text('No se ha podido enviar el control: $e')),
          );
        });
    final kept = {for (final p in checkIn.photos) p.path};
    for (final old in widget.existing?.photos ?? const <CheckInPhoto>[]) {
      if (!kept.contains(old.path)) unawaited(queue.enqueueDelete(old.path));
    }
    for (final n in _newPhotos.values) {
      if (kept.contains(n.photo.path)) {
        unawaited(queue.enqueueUpload(n.photo.path, n.processed.bytes));
      }
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          widget.existing == null ? 'Control enviado' : 'Control corregido',
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final existing = widget.existing;
    // Columna completa y no ListView: una lista perezosa destruye los campos
    // que salen de la pantalla y, en web, el campo activo perdía el texto.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (existing != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _readOnly
                    ? 'Tu entrenador ya lo ha revisado: no se puede cambiar.'
                    : 'Enviado. Puedes corregirlo hasta que tu entrenador lo revise.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          SectionCard(
            title: '¿Cómo ha ido la semana?',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final field in widget.fields) ...[
                  const SizedBox(height: 8),
                  Text(
                    field.label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: _missing.contains(field.id)
                          ? theme.colorScheme.error
                          : null,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final option in field.options)
                        ChoiceChip(
                          label: Text(option),
                          selected: _answers[field.id] == option,
                          onSelected: _readOnly
                              ? null
                              : (_) => setState(() {
                                  _answers[field.id] = option;
                                  _missing.remove(field.id);
                                }),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Descanso y valoración',
            child: Column(
              children: [
                TextField(
                  key: const Key('sleepHours'),
                  controller: _sleep,
                  readOnly: _readOnly,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Horas de sueño (media)',
                    hintText: '7,5',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('satisfaction'),
                  controller: _satisfaction,
                  readOnly: _readOnly,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Satisfacción con la semana',
                  ),
                ),
                TextField(
                  key: const Key('comments'),
                  controller: _comments,
                  readOnly: _readOnly,
                  maxLength: 5000,
                  minLines: 3,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    labelText: 'Comentarios para tu entrenador',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Fotos de progreso',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Opcionales. Solo las ve tu entrenador. Se guardan sin '
                  'ubicación ni datos de la cámara.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, c) {
                    final width = (c.maxWidth - 12) / 2;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final pose in PhotoPose.values)
                          SizedBox(
                            width: width,
                            child: _PhotoSlot(
                              pose: pose,
                              photo: _photos[pose],
                              newBytes: _newPhotos[_photos[pose]?.path]
                                  ?.processed
                                  .bytes,
                              busy: _busyPoses.contains(pose),
                              readOnly: _readOnly,
                              onPick: () => _pick(pose),
                              onRemove: () => _remove(pose),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          if (!_readOnly) ...[
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _busyPoses.isEmpty ? _submit : null,
              icon: const Icon(Icons.send_rounded, size: 19),
              label: Text(
                existing == null ? 'Enviar control' : 'Guardar cambios',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({
    required this.pose,
    required this.photo,
    required this.newBytes,
    required this.busy,
    required this.readOnly,
    required this.onPick,
    required this.onRemove,
  });

  final PhotoPose pose;
  final CheckInPhoto? photo;
  final Uint8List? newBytes;
  final bool busy;
  final bool readOnly;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final photo = this.photo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 3 / 4,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ColoredBox(
              color: theme.colorScheme.surfaceContainerHighest,
              child: busy
                  ? const Center(child: CircularProgressIndicator())
                  : newBytes != null
                  ? Image.memory(newBytes!, fit: BoxFit.cover)
                  : photo != null
                  ? ProgressPhotoImage(path: photo.path)
                  // El botón «Añadir foto» de debajo hace lo mismo y tiene
                  // nombre accesible.
                  : ExcludeSemantics(
                      child: InkWell(
                        onTap: readOnly ? null : onPick,
                        child: Center(
                          child: Icon(
                            Icons.add_a_photo_outlined,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(pose.label, style: theme.textTheme.labelLarge),
            ),
            if (!readOnly && photo != null) ...[
              IconButton(
                tooltip: 'Cambiar foto de ${pose.label.toLowerCase()}',
                visualDensity: VisualDensity.compact,
                onPressed: busy ? null : onPick,
                icon: const Icon(Icons.autorenew_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'Quitar foto de ${pose.label.toLowerCase()}',
                visualDensity: VisualDensity.compact,
                onPressed: busy ? null : onRemove,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
              ),
            ] else if (!readOnly)
              IconButton(
                tooltip: 'Añadir foto de ${pose.label.toLowerCase()}',
                visualDensity: VisualDensity.compact,
                onPressed: busy ? null : onPick,
                icon: const Icon(Icons.add_rounded, size: 20),
              ),
          ],
        ),
      ],
    );
  }
}

/// Foto ya guardada: primero la copia local si aún no se ha subido; si no,
/// la descarga autenticada.
class ProgressPhotoImage extends ConsumerWidget {
  const ProgressPhotoImage({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(photoQueueProvider);
    return ValueListenableBuilder(
      valueListenable: queue.pending,
      builder: (context, pending, _) {
        if (pending.contains(path)) {
          return Stack(
            fit: StackFit.expand,
            children: [
              FutureBuilder(
                future: queue.localBytes(path),
                builder: (context, snap) => switch (snap.data) {
                  final bytes? => Image.memory(bytes, fit: BoxFit.cover),
                  null => const SizedBox.shrink(),
                },
              ),
              const Align(
                alignment: Alignment.bottomCenter,
                child: _Tag(icon: Icons.schedule_rounded, text: 'Sin subir'),
              ),
            ],
          );
        }
        return switch (ref.watch(photoBytesProvider(path))) {
          AsyncData(value: final bytes?) => Image.memory(
            bytes,
            fit: BoxFit.cover,
          ),
          AsyncData() => const Center(
            child: _Tag(icon: Icons.cloud_upload_outlined, text: 'Subiendo…'),
          ),
          AsyncError() => const Center(
            child: Icon(Icons.broken_image_outlined),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        };
      },
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.all(6),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.white),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(color: Colors.white, fontSize: 12)),
      ],
    ),
  );
}
