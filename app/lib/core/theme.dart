import 'package:material_ui/material_ui.dart';

/// 새잎 팔레트. 초록은 "지금 할 일"과 "잘했어요"를 뜻하고, 메뉴 네 색은 색각이 달라도 서로 구분된다.
abstract final class C {
  static const ground = Color(0xFFF1FAF2);
  static const ink = Color(0xFF12301F);
  static const soft = Color(0xFF476354);
  static const line = Color(0xFFD5EADA);
  static const outline = Color(0xFF68907A);
  static const primary = Color(0xFF0A7D45);
  static const primarySoft = Color(0xFFDDF5E4);
  static const menuTasks = Color(0xFF0A7D45);
  static const menuGames = Color(0xFFFFDC4F);
  static const menuPhotos = Color(0xFFFE8994);
  static const menuAdd = Color(0xFF73BFFE);
  static const done = Color(0xFF0A7D45);
  static const doneSoft = Color(0xFFDDF5E4);
  static const warn = Color(0xFF7F4D00);
  static const warnSoft = Color(0xFFFFF1C4);
  static const danger = Color(0xFFC62828);
  static const header = Color(0xFF0A7D45);
  static const sunday = Color(0xFFCC2936);
  static const saturday = Color(0xFF1B62C4);

  /// PC처럼 넓은 화면에서 종이 바깥.
  static const backdrop = Color(0xFFD3F0DB);
  static const flower = Color(0xFFF2606F);
  static const flowers = [flower, Color(0xFFF5B700), Color(0xFF3F9FEA)];

  /// 바탕색에 맞는 글자색. 밝은 노랑·분홍·하늘 위에서는 흰 글자가 읽히지 않는다.
  static Color on(Color background) => background.computeLuminance() < 0.3 ? Colors.white : ink;
}

/// 일정에 붙이는 그림. 서버에는 이름만 저장한다.
const scheduleIcons = <String, (IconData, String)>{
  'pill': (Icons.medication, '약 먹기'),
  'hospital': (Icons.local_hospital, '병원 가기'),
  'meal': (Icons.rice_bowl, '밥 먹기'),
  'water': (Icons.local_drink, '물 마시기'),
  'walk': (Icons.directions_walk, '산책하기'),
  'exercise': (Icons.accessibility_new, '운동하기'),
  'center': (Icons.directions_bus, '센터 가기'),
  'phone': (Icons.phone, '전화하기'),
  'people': (Icons.groups, '가족 만나기'),
  'bath': (Icons.bathtub, '목욕하기'),
  'shopping': (Icons.shopping_basket, '장 보기'),
  'faith': (Icons.auto_stories, '예배·기도'),
  'sleep': (Icons.bedtime, '잠자기'),
  'etc': (Icons.event_note, '다른 일'),
};
IconData iconOf(String? name) => (scheduleIcons[name] ?? scheduleIcons['etc']!).$1;

/// 손가락으로 눌렀을 때는 빼고, 키보드로 옮겨 왔을 때만 자리를 표시한다.
bool _keyboardFocus(Set<WidgetState> s) =>
    s.contains(WidgetState.focused) &&
    !s.contains(WidgetState.hovered) &&
    FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

ThemeData buildTheme() {
  const shape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16)));
  const button = TextStyle(fontFamily: 'Pretendard', fontSize: 18, fontWeight: FontWeight.w700);
  final scheme = ColorScheme.fromSeed(seedColor: C.primary).copyWith(
    primary: C.primary,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: C.ink,
    onSurfaceVariant: C.soft,
    error: C.danger,
    outline: C.outline,
    secondaryContainer: C.primarySoft,
    onSecondaryContainer: C.ink,
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Pretendard',
    scaffoldBackgroundColor: C.ground,
    appBarTheme: const AppBarTheme(
      backgroundColor: C.ground,
      foregroundColor: C.ink,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'Pretendard', fontSize: 22, fontWeight: FontWeight.w800, color: C.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 54), textStyle: button, shape: shape).copyWith(
        side: WidgetStateProperty.resolveWith(
          (s) => _keyboardFocus(s) ? const BorderSide(color: Color(0xFFFFDC4F), width: 4) : null,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style:
          OutlinedButton.styleFrom(
            minimumSize: const Size(64, 54),
            textStyle: button,
            shape: shape,
            foregroundColor: C.ink,
            backgroundColor: Colors.white,
          ).copyWith(
            side: WidgetStateProperty.resolveWith(
              (s) => _keyboardFocus(s)
                  ? const BorderSide(color: C.primary, width: 4)
                  : const BorderSide(color: C.outline, width: 1.5),
            ),
          ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: C.primary,
        textStyle: button.copyWith(fontSize: 17),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Pretendard',
          fontSize: 14,
          color: s.contains(WidgetState.selected) ? C.ink : C.soft,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
    ),
    // 기본 회색 음영은 밝은 바탕에서 때 묻은 것처럼 보여 초록으로 바꾼다.
    hoverColor: C.primary.withValues(alpha: 0.06),
    focusColor: C.primary.withValues(alpha: 0.12),
    splashColor: C.primary.withValues(alpha: 0.14),
    highlightColor: C.primary.withValues(alpha: 0.08),
    segmentedButtonTheme: const SegmentedButtonThemeData(
      style: ButtonStyle(
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8, vertical: 16)),
        textStyle: WidgetStatePropertyAll(
          TextStyle(fontFamily: 'Pretendard', fontSize: 17, fontWeight: FontWeight.w700),
        ),
        shape: WidgetStatePropertyAll(shape),
      ),
    ),
    dividerTheme: const DividerThemeData(color: C.line, space: 1, thickness: 1),
    chipTheme: const ChipThemeData(
      backgroundColor: Colors.white,
      side: BorderSide(color: C.line),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: C.ground),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(fontFamily: 'Pretendard', fontSize: 17, fontWeight: FontWeight.w500),
    ),
  );
}

/// 흰 카드의 모양. 그림자 대신 얇은 선으로 나눈다.
const cardShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(20)),
  side: BorderSide(color: C.line),
);

/// PC에서는 가운데 종이 한 장처럼 보여 준다.
class PaperFrame extends StatelessWidget {
  const PaperFrame({required this.child, super.key});
  final Widget child;
  static const _width = 640.0;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width <= 760) return child;
    return ColoredBox(
      color: C.backdrop,
      child: Center(
        child: Container(
          width: _width,
          decoration: const BoxDecoration(
            color: C.ground,
            boxShadow: [BoxShadow(color: Color(0x1A12301F), blurRadius: 32)],
          ),
          child: MediaQuery(
            data: media.copyWith(size: Size(_width, media.size.height)),
            child: ClipRect(child: child),
          ),
        ),
      ),
    );
  }
}

/// 눌러서 쓰는 카드와 큰 버튼의 바탕. 키보드로 옮겨 가면 굵은 테두리로 자리를 알려 준다.
class TapCard extends StatefulWidget {
  const TapCard({required this.onTap, required this.child, this.color = Colors.white, this.side, super.key});
  final VoidCallback? onTap;
  final Widget child;
  final Color color;
  final BorderSide? side;
  @override
  State<TapCard> createState() => _TapCardState();
}

class _TapCardState extends State<TapCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final dark = C.on(widget.color) == Colors.white;
    final ink = (dark ? Colors.white : C.primary).withValues(alpha: 0.14);
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: _focused ? Border.all(color: dark ? const Color(0xFFFFDC4F) : C.primary, width: 5) : null,
        ),
        child: Material(
          color: widget.color,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: widget.side ?? BorderSide.none),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            onFocusChange: (v) =>
                setState(() => _focused = v && FocusManager.instance.highlightMode == FocusHighlightMode.traditional),
            splashColor: ink,
            highlightColor: ink,
            hoverColor: ink.withValues(alpha: 0.07),
            focusColor: Colors.transparent,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// 화면 제목과 묶음 제목. 화면 읽기 기능에서 제목으로 건너뛸 수 있다.
class Heading extends StatelessWidget {
  const Heading(this.text, {required this.size, super.key});
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: WordText(
      text,
      style: TextStyle(fontSize: size, height: 1.3, fontWeight: FontWeight.w800, letterSpacing: -size * 0.02),
    ),
  );
}

/// 넓은 화면에서 글줄이 너무 길어지지 않게 가운데로 모은다.
class Centered extends StatelessWidget {
  const new({required this.child, this.width = 700, super.key});
  final Widget child;
  final double width;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: child,
    ),
  );
}

/// 한국어 낱말 가운데서 줄이 바뀌지 않게 한다. ("드세/요" 방지)
class WordText extends StatelessWidget {
  const new(this.text, {this.style, this.textAlign, super.key});
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  static String join(String s) => s.replaceAllMapped(RegExp(r'\S{2,12}'), (m) => m[0]!.split('').join('\u2060'));

  @override
  Widget build(BuildContext context) => Text(join(text), semanticsLabel: text, style: style, textAlign: textAlign);
}

void toast(BuildContext context, String message) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(message)));

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String yes,
  String? body,
  bool danger = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        content: body == null ? null : Text(body, style: const TextStyle(fontSize: 18, height: 1.5)),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('아니요')),
          FilledButton(
            style: danger ? FilledButton.styleFrom(backgroundColor: C.danger) : null,
            onPressed: () => Navigator.pop(c, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;
