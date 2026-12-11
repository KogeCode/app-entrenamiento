import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:material_ui/material_ui.dart';

class TrainerMark extends StatelessWidget {
  const TrainerMark({super.key, this.height = 36});
  final double height;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/duve-martinez.png',
    height: height,
    semanticLabel: 'Logotipo del entrenador',
  );
}

class JournalCover extends StatelessWidget {
  const JournalCover({super.key, required this.child, this.compact = false});

  final Widget child;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(24),
        topRight: Radius.circular(24),
        bottomLeft: Radius.circular(24),
        bottomRight: Radius.circular(5),
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: ColoredBox(
              color: journalInk,
              child: Image.asset(
                'assets/gimnasio.webp',
                fit: BoxFit.cover,
                alignment: Alignment.centerRight,
                excludeFromSemantics: true,
              ),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xED1C1714),
                    Color(0xC31C1714),
                    Color(0x601C1714),
                  ],
                  stops: [0, .56, 1],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 22,
            child: Container(width: 38, height: 4, color: journalOrange),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 148 : 211),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1,
                child: child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
