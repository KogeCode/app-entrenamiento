import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:entrenamiento_ui/entrenamiento_ui.dart';

import 'check_in_page.dart';

/// Pesaje por fecha (con pasos, cardio y vacaciones), evolución de las medias
/// semanales, controles semanales y feedback del entrenador.
class ProgresoPage extends ConsumerWidget {
  const ProgresoPage({super.key, required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final logsValue = ref.watch(recentDailyLogsProvider(clientId));
    final feedback = ref.watch(feedbackProvider(clientId)).value ?? const [];
    final checkIns = ref.watch(checkInsProvider(clientId)).value ?? const [];
    return AsyncView(
      value: logsValue,
      builder: (logs) {
        final weeks = [
          for (var i = 0; i < 12; i++)
            WeekSummary.compute(today.weekStart.addDays(-7 * i), logs),
        ];
        // Columna completa y no ListView: así el formulario del día no se
        // destruye (ni pierde lo escrito) al desplazarse hasta las medias.
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tu seguimiento',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 16),
              DailyLogForm(clientId: clientId, logs: logs, today: today),
              const SizedBox(height: 20),
              SectionCard(
                title: 'Evolución',
                child: Column(
                  children: [
                    TrendChart(
                      title: 'Peso medio semanal',
                      points: [
                        for (final w in weeks.reversed)
                          TrendPoint(
                            '${w.weekStart.day}/${w.weekStart.month}',
                            w.averageWeightKg,
                          ),
                      ],
                      format: (v) =>
                          '${v.toStringAsFixed(1).replaceAll('.', ',')} kg',
                    ),
                    const SizedBox(height: 20),
                    TrendChart(
                      title: 'Pasos al día (media)',
                      color: Theme.of(context).colorScheme.tertiary,
                      points: [
                        for (final w in weeks.reversed)
                          TrendPoint(
                            '${w.weekStart.day}/${w.weekStart.month}',
                            w.averageSteps?.toDouble(),
                          ),
                      ],
                      format: thousands,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                title: 'Controles semanales',
                child: Column(
                  children: [
                    for (final w in weeks.take(4))
                      _CheckInTile(
                        weekStart: w.weekStart,
                        state: checkInStateFor(
                          w.weekStart,
                          checkIns
                              .where((c) => c.weekStart == w.weekStart)
                              .firstOrNull,
                          today,
                          vacationWeek: w.isVacation,
                        ),
                        onTap: () => openCheckIn(
                          context,
                          clientId: clientId,
                          weekStart: w.weekStart,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                title: 'Media semanal',
                child: Column(
                  children: [
                    for (final w in weeks)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Semana del ${w.weekStart.day}/${w.weekStart.month}',
                        ),
                        subtitle: w.averageSteps == null
                            ? null
                            : Text(
                                '${thousands(w.averageSteps!)} pasos/día · '
                                '${w.cardioSessions} sesiones de cardio',
                              ),
                        trailing: Text(w.averageLabel),
                      ),
                  ],
                ),
              ),
              if (feedback.isNotEmpty) ...[
                const SizedBox(height: 16),
                SectionCard(
                  title: 'Feedback de tu entrenador',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final f in feedback)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'Semana del ${f.weekStart.day}/${f.weekStart.month}',
                          ),
                          subtitle: Text(f.message),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _CheckInTile extends StatelessWidget {
  const _CheckInTile({
    required this.weekStart,
    required this.state,
    required this.onTap,
  });

  final LocalDate weekStart;
  final CheckInState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, label) = switch (state) {
      CheckInState.pending => (Icons.edit_note_rounded, 'Pendiente'),
      CheckInState.submitted => (Icons.check_rounded, 'Enviado'),
      CheckInState.reviewed => (Icons.done_all_rounded, 'Revisado'),
      CheckInState.missed => (Icons.error_outline_rounded, 'No enviado'),
      CheckInState.vacation => (Icons.beach_access_outlined, 'Vacaciones'),
    };
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text('Semana del ${weekStart.day}/${weekStart.month}'),
      subtitle: Text(label),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}

/// Añadir o corregir el registro de un día.
class DailyLogForm extends ConsumerStatefulWidget {
  const DailyLogForm({
    super.key,
    required this.clientId,
    required this.logs,
    required this.today,
  });

  final String clientId;
  final List<DailyLog> logs;
  final LocalDate today;

  @override
  ConsumerState<DailyLogForm> createState() => _DailyLogFormState();
}

class _DailyLogFormState extends ConsumerState<DailyLogForm> {
  late LocalDate _date = widget.today;
  final _weight = TextEditingController();
  final _steps = TextEditingController();
  final _cardio = TextEditingController();
  bool _stepsEdited = false;
  bool _vacation = false;

  @override
  void didUpdateWidget(DailyLogForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_stepsEdited) {
      final text =
          widget.logs
              .where((l) => l.date == _date)
              .firstOrNull
              ?.steps
              ?.toString() ??
          '';
      if (_steps.text != text) _steps.text = text;
    }
  }

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _weight.dispose();
    _steps.dispose();
    _cardio.dispose();
    super.dispose();
  }

  void _load() {
    final log = widget.logs.where((l) => l.date == _date).firstOrNull;
    _weight.text = log?.weightKg?.toStringAsFixed(1).replaceAll('.', ',') ?? '';
    _stepsEdited = false;
    _steps.text = log?.steps?.toString() ?? '';
    _cardio.text = log?.cardioMinutes?.toString() ?? '';
    _vacation = log?.vacation ?? false;
    _error = null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_date.year, _date.month, _date.day),
      firstDate: now.subtract(const Duration(days: 90)),
      lastDate: now,
    );
    if (picked != null) {
      setState(() {
        _date = LocalDate.fromDateTime(picked);
        _load();
      });
    }
  }

  Future<void> _save() async {
    final weightText = _weight.text.trim();
    final weight = parseWeightInput(weightText);
    if (weightText.isNotEmpty && weight == null) {
      setState(() => _error = 'Escribe el peso en kg, por ejemplo 84,6');
      return;
    }
    final steps = int.tryParse(_steps.text.trim());
    if (_steps.text.trim().isNotEmpty &&
        (steps == null || steps < 0 || steps > 200000)) {
      setState(() => _error = 'Escribe entre 0 y 200.000 pasos');
      return;
    }
    final cardio = int.tryParse(_cardio.text.trim());
    setState(() {
      _saving = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    // Sin conexión, la escritura queda en la caché y se sincroniza después:
    // no se espera a la confirmación del servidor para no bloquear la pantalla.
    ref
        .read(clientRepositoryProvider)
        .saveDailyLog(
          widget.clientId,
          DailyLog(
            date: _date,
            weightKg: _vacation ? null : weight,
            steps: steps,
            cardioMinutes: cardio,
            vacation: _vacation,
          ),
          editSteps: _stepsEdited,
        )
        .catchError((Object e) {
          messenger.showSnackBar(
            SnackBar(content: Text('No se ha podido guardar: $e')),
          );
        });
    _stepsEdited = false;
    messenger.showSnackBar(const SnackBar(content: Text('Guardado')));
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final isToday = _date == widget.today;
    return SectionCard(
      title: 'Registro del día',
      trailing: TextButton.icon(
        onPressed: _pickDate,
        icon: const Icon(Icons.calendar_today, size: 18),
        label: Text(isToday ? 'Hoy' : '${_date.day}/${_date.month}'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Vacaciones'),
            subtitle: const Text('El día no cuenta en la media'),
            value: _vacation,
            onChanged: (v) => setState(() => _vacation = v),
          ),
          if (!_vacation) ...[
            TextField(
              key: const Key('weight'),
              controller: _weight,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Peso (kg)',
                hintText: '84,6',
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _steps,
                  onChanged: (_) => _stepsEdited = true,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Pasos'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _cardio,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Cardio (min)'),
                ),
              ),
            ],
          ),
          if (widget.logs.any((l) => l.date == _date && l.syncedSteps))
            const Text(
              'Si corriges los pasos, se conservará tu cifra para este día.',
            ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}
