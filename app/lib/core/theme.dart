import 'package:material_ui/material_ui.dart';

/// 따뜻한 종이 바탕에 먹색과 구릿빛. withtime.kr과 같은 결이다.
abstract final class C {
  static const ink = Color(0xFF24201C);
  static const soft = Color(0xFF5C554D);
  static const accent = Color(0xFF8A5D3B);
  static const line = Color(0xFFDDD6CA);
  static const ground = Color(0xFFF4F1EB);

  /// PC처럼 넓은 화면에서 종이 바깥.
  static const backdrop = Color(0xFFE9E4DA);
  static const red = Color(0xFFB3352B);
  static const saturday = Color(0xFF2F5597);
  static const green = Color(0xFF4E6136);
  static const greenSoft = Color(0xFFE7EAD9);
  static const plum = Color(0xFF6E4657);
  static const amber = Color(0xFF85500F);
  static const amberSoft = Color(0xFFF7E8CF);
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

ThemeData buildTheme() {
  const shape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16)));
  const button = TextStyle(fontFamily: 'Pretendard', fontSize: 18, fontWeight: FontWeight.w700);
  final scheme = ColorScheme.fromSeed(seedColor: C.accent).copyWith(
    primary: C.ink,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: C.ink,
    onSurfaceVariant: C.soft,
    error: C.red,
    outline: const Color(0xFF8C8172),
    secondaryContainer: const Color(0xFFEBDFD0),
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
      style: FilledButton.styleFrom(minimumSize: const Size(64, 54), textStyle: button, shape: shape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 54),
        textStyle: button,
        shape: shape,
        foregroundColor: C.ink,
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFF8C8172), width: 1.5),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: C.accent,
        textStyle: button.copyWith(fontSize: 17),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
    ),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: C.ground),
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
    if (media.size.width <= 900) return child;
    return ColoredBox(
      color: C.backdrop,
      child: Center(
        child: Container(
          width: _width,
          decoration: const BoxDecoration(
            color: C.ground,
            boxShadow: [BoxShadow(color: Color(0x1F24201C), blurRadius: 32)],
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

/// 넓은 화면에서 글줄이 너무 길어지지 않게 가운데로 모은다.
class Centered extends StatelessWidget {
  const new({required this.child, this.width = 620, super.key});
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
            style: danger ? FilledButton.styleFrom(backgroundColor: C.red) : null,
            onPressed: () => Navigator.pop(c, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;
