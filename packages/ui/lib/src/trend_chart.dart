import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Un punto de la gráfica: `value` nulo deja un hueco (semana sin datos).
class TrendPoint {
  const TrendPoint(this.label, this.value);

  final String label;
  final double? value;
}

/// Gráfica de línea sencilla para medias semanales (peso, pasos).
///
/// Los puntos van del más antiguo al más reciente. Las semanas sin datos
/// cortan la línea en vez de inventar un valor.
class TrendChart extends StatelessWidget {
  const TrendChart({
    super.key,
    required this.title,
    required this.points,
    required this.format,
    this.height = 150,
    this.color,
  });

  final String title;
  final List<TrendPoint> points;
  final String Function(double) format;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final values = [
      for (final p in points)
        if (p.value != null) p,
    ];
    final line = color ?? theme.colorScheme.primary;
    final description = values.isEmpty
        ? '$title: sin datos'
        : values.length == 1
        ? '$title: ${format(values.single.value!)} (${values.single.label})'
        : '$title: de ${format(values.first.value!)} (${values.first.label}) '
              'a ${format(values.last.value!)} (${values.last.label})';
    return Semantics(
      label: description,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
              if (values.isNotEmpty)
                Text(
                  format(values.last.value!),
                  style: theme.textTheme.titleSmall?.copyWith(color: line),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: height,
            width: double.infinity,
            child: values.isEmpty
                ? Center(
                    child: Text(
                      'Sin datos todavía',
                      style: theme.textTheme.bodySmall,
                    ),
                  )
                : CustomPaint(
                    painter: _TrendPainter(
                      points: points,
                      format: format,
                      line: line,
                      grid: theme.colorScheme.outlineVariant,
                      labelStyle:
                          theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ) ??
                          const TextStyle(fontSize: 11),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.points,
    required this.format,
    required this.line,
    required this.grid,
    required this.labelStyle,
  });

  final List<TrendPoint> points;
  final String Function(double) format;
  final Color line;
  final Color grid;
  final TextStyle labelStyle;

  TextPainter _text(String s) =>
      TextPainter(
          text: TextSpan(text: s, style: labelStyle),
        )
        ..textDirection = TextDirection.ltr
        ..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final values = [for (final p in points) ?p.value];
    var lo = values.reduce(math.min);
    var hi = values.reduce(math.max);
    if (hi - lo < 1e-9) {
      // Valor constante: un margen para que la línea quede centrada.
      final pad = hi.abs() * 0.02 + 1;
      lo -= pad;
      hi += pad;
    } else {
      final pad = (hi - lo) * 0.12;
      lo -= pad;
      hi += pad;
    }

    final hiLabel = _text(format(hi));
    final loLabel = _text(format(lo));
    final firstX = _text(points.first.label);
    final lastX = _text(points.last.label);
    final left = math.max(hiLabel.width, loLabel.width) + 8;
    final bottom = firstX.height + 6;
    final chart = Rect.fromLTRB(left, 6, size.width - 6, size.height - bottom);

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = chart.top + chart.height * i / 2;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
    }
    hiLabel.paint(canvas, Offset(0, chart.top - hiLabel.height / 2));
    loLabel.paint(canvas, Offset(0, chart.bottom - loLabel.height / 2));
    firstX.paint(canvas, Offset(chart.left, chart.bottom + 4));
    if (points.length > 1) {
      lastX.paint(canvas, Offset(chart.right - lastX.width, chart.bottom + 4));
    }

    Offset at(int i, double v) => Offset(
      points.length == 1
          ? chart.center.dx
          : chart.left + chart.width * i / (points.length - 1),
      chart.bottom - chart.height * (v - lo) / (hi - lo),
    );

    final stroke = Paint()
      ..color = line
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final path = Path();
    var drawing = false;
    for (final (i, p) in points.indexed) {
      final v = p.value;
      if (v == null) {
        drawing = false;
        continue;
      }
      final o = at(i, v);
      if (drawing) {
        path.lineTo(o.dx, o.dy);
      } else {
        path.moveTo(o.dx, o.dy);
        drawing = true;
      }
    }
    canvas.drawPath(path, stroke);

    final dot = Paint()..color = line;
    final lastIndex = points.lastIndexWhere((p) => p.value != null);
    for (final (i, p) in points.indexed) {
      if (p.value case final v?) {
        canvas.drawCircle(at(i, v), i == lastIndex ? 4.5 : 3, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.points != points || old.line != line || old.grid != grid;
}
