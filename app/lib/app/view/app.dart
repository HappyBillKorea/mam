import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/app/app_cubit.dart';
import 'package:mam/care/care_cubit.dart';
import 'package:mam/care/care_home.dart';
import 'package:mam/care/start_page.dart';
import 'package:mam/core/session.dart';
import 'package:mam/core/theme.dart';
import 'package:mam/mom/mom_cubit.dart';
import 'package:mam/mom/mom_home.dart';
import 'package:material_ui/material_ui.dart';

class App extends StatelessWidget {
  const new({required this.cubit, super.key});
  final AppCubit cubit;

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: cubit,
    child: BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final app = MaterialApp(
          // 역할이 바뀌면 열려 있던 화면을 모두 버리고 새로 시작한다.
          key: ValueKey(state.role),
          title: '엄마의 하루',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          locale: const Locale('ko'),
          supportedLocales: const [Locale('ko')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) =>
              MediaQuery.withClampedTextScaling(maxScaleFactor: 1.4, child: PaperFrame(child: child!)),
          home: switch (state.role) {
            null => const StartPage(),
            Role.mom => const MomHome(),
            Role.care => const CareHome(),
          },
        );
        return switch (state.role) {
          null => app,
          Role.mom => BlocProvider(
            key: const ValueKey('mom'),
            create: (_) => MomCubit(app: cubit)..start(),
            child: app,
          ),
          Role.care => BlocProvider(
            key: const ValueKey('care'),
            create: (_) => CareCubit(app: cubit)..start(),
            child: app,
          ),
        };
      },
    ),
  );
}
