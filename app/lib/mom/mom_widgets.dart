import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/app/app_cubit.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/theme.dart';
import 'package:mam/core/time.dart';
import 'package:mam/mom/mom_cubit.dart';
import 'package:material_ui/material_ui.dart';

/// 엄마 화면의 틀. 나가는 길은 언제나 왼쪽 위 '처음으로' 하나다.
class MomPage extends StatelessWidget {
  const new({required this.child, this.bottom, this.speak, this.background = C.ground, super.key});
  final Widget child;
  final Widget? bottom;
  final String? speak;
  final Color background;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: background,
    body: SafeArea(
      child: Centered(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.25,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 60),
                        textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 22, fontWeight: FontWeight.w700),
                      ),
                      onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                      icon: const Icon(Icons.home, size: 30),
                      label: const Text('처음으로'),
                    ),
                    if (speak != null) SpeakButton(speak!),
                  ],
                ),
              ),
            ),
            Expanded(child: child),
            if (bottom != null) Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), child: bottom),
          ],
        ),
      ),
    ),
  );
}

class SpeakButton extends StatelessWidget {
  const new(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 60),
      textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 22, fontWeight: FontWeight.w700),
    ),
    onPressed: () => unawaited(context.read<AppCubit>().speaker.say(text, force: true)),
    icon: const Icon(Icons.volume_up, size: 30),
    label: const Text('듣기'),
  );
}

class BigButton extends StatelessWidget {
  const new(
    this.label, {
    required this.onTap,
    this.icon,
    this.color = C.primary,
    this.outlined = false,
    this.dim = true,
    super.key,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color color;
  final bool outlined;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final fg = outlined ? C.ink : C.on(color);
    return TapCard(
      onTap: onTap,
      dim: dim,
      color: outlined ? Colors.white : color,
      side: outlined ? const BorderSide(color: C.outline, width: 2) : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 84, minWidth: double.infinity),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 38, color: fg), const SizedBox(width: 14)],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 28, height: 1.25, fontWeight: FontWeight.w800, color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 일정 한 줄. 목록과 첫 화면에서 함께 쓴다.
class ScheduleCard extends StatelessWidget {
  const new(this.s, {required this.onTap, this.done, this.label, super.key});
  final Schedule s;
  final int? done;
  final String? label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDone = done != null;
    return TapCard(
      onTap: onTap,
      color: isDone ? C.doneSoft : Colors.white,
      side: const BorderSide(color: C.line),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Icon(isDone ? Icons.check_circle : iconOf(s.icon), size: 52, color: isDone ? C.done : C.accent),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (label != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(color: C.warnSoft, borderRadius: BorderRadius.circular(99)),
                      child: Text(
                        label!,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: C.warn),
                      ),
                    ),
                  Text(
                    sayTime(s.time),
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: C.soft),
                  ),
                  WordText(s.title, style: const TextStyle(fontSize: 30, height: 1.25, fontWeight: FontWeight.w800)),
                  if (isDone)
                    Text(
                      '${sayMs(done!)}에 했어요',
                      style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: C.done),
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 36, color: C.soft),
          ],
        ),
      ),
    );
  }
}

/// 오늘 핀 꽃.
class Flowers extends StatelessWidget {
  const new(this.count, {this.size = 34, super.key});
  final int count;
  final double size;
  static const List<Color> _colors = C.flowers;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Wrap(
      alignment: WrapAlignment.center,
      children: [
        for (var i = 0; i < count.clamp(0, 14); i++)
          Icon(Icons.local_florist, size: size, color: _colors[i % _colors.length]),
      ],
    ),
  );
}

Future<void> go(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// 칭찬 화면. 일정을 마치거나 놀이를 끝내면 나온다.
class PraisePage extends StatefulWidget {
  const new({required this.title, required this.message, super.key});
  final String title;
  final String message;
  @override
  State<PraisePage> createState() => _PraisePageState();
}

class _PraisePageState extends State<PraisePage> {
  @override
  void initState() {
    super.initState();
    unawaited(context.read<AppCubit>().speaker.say('${widget.title} ${widget.message}'));
  }

  @override
  Widget build(BuildContext context) {
    final flowers = context.select<MomCubit, int>((c) => c.state.flowers);
    final still = MediaQuery.disableAnimationsOf(context);
    return MomPage(
      background: C.doneSoft,
      bottom: BigButton('좋아요', color: C.done, onTap: () => Navigator.of(context).popUntil((r) => r.isFirst)),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: still ? 1 : 0.3, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: const Icon(Icons.local_florist, size: 150, color: C.flower),
              ),
              const SizedBox(height: 16),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              WordText(
                widget.message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 26, height: 1.4, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 28),
              if (flowers > 0) ...[
                Text(
                  '오늘 핀 꽃 $flowers송이',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: C.done),
                ),
                const SizedBox(height: 8),
                Flowers(flowers, size: 44),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 보여 줄 것이 없을 때. 까닭을 말하고 다음에 할 일을 하나 권한다.
class EmptyNote extends StatelessWidget {
  const EmptyNote({required this.icon, required this.text, super.key});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: const BoxDecoration(color: C.accentSoft, shape: BoxShape.circle),
            child: Icon(icon, size: 64, color: C.accent),
          ),
          const SizedBox(height: 20),
          WordText(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 28, height: 1.45, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    ),
  );
}
