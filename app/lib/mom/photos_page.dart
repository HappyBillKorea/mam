import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cached_network_image_platform_interface/cached_network_image_platform_interface.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/app/app_cubit.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/theme.dart';
import 'package:mam/mom/games_page.dart';
import 'package:mam/mom/mom_cubit.dart';
import 'package:mam/mom/mom_widgets.dart';
import 'package:material_ui/material_ui.dart';

class FamilyPhoto extends StatelessWidget {
  const new(this.photo, {this.fit = BoxFit.contain, super.key});
  final Photo photo;
  final BoxFit fit;
  @override
  Widget build(BuildContext context) {
    final api = context.read<AppCubit>().api;
    return Semantics(
      image: true,
      label: photo.caption,
      child: CachedNetworkImage(
        imageUrl: api.photoUrl(photo.id),
        httpHeaders: api.headers,
        imageRenderMethodForWeb: ImageRenderMethodForWeb.HttpGet,
        fit: fit,
        placeholder: (_, _) => const Center(child: CircularProgressIndicator()),
        errorWidget: (_, _, _) => const Center(
          child: Text(
            '사진을 불러오지 못했어요',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, color: C.soft),
          ),
        ),
      ),
    );
  }
}

class PhotosPage extends StatefulWidget {
  const new({super.key});
  @override
  State<PhotosPage> createState() => _PhotosPageState();
}

class _PhotosPageState extends State<PhotosPage> {
  late final MomCubit _cubit = context.read<MomCubit>();
  late final List<Photo> _photos = _cubit.state.photos;
  final _seen = <String>{};
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _show();
  }

  void _show() {
    if (_photos.isEmpty) return;
    _seen.add(_photos[_i].id);
    unawaited(context.read<AppCubit>().speaker.say(_sayOf(_photos[_i])));
  }

  String _sayOf(Photo p) => '${p.year} ${p.caption}';

  /// 글자를 크게 키워도 사진 자리가 남도록 설명 글씨의 확대를 제한한다.
  Widget _caption(Widget child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.4, child: child);

  void _move(int d) {
    setState(() => _i = (_i + d) % _photos.length);
    _show();
  }

  @override
  void dispose() {
    final n = _seen.length;
    if (n > 0) {
      unawaited(Future.microtask(() => _cubit.isClosed ? null : _cubit.log('photo', data: {'count': n})));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_photos.isEmpty) {
      return MomPage(
        speak: '아직 사진이 없어요. 가족에게 사진을 넣어 달라고 해 보세요.',
        bottom: BigButton(
          '놀이하러 가기',
          icon: Icons.extension,
          color: C.menuGames,
          onTap: () =>
              Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const GamesPage())),
        ),
        child: const EmptyNote(icon: Icons.photo_library, text: '아직 사진이 없어요.\n가족에게 사진을 넣어 달라고 해 보세요.'),
      );
    }
    final p = _photos[_i];
    return MomPage(
      speak: _sayOf(p),
      bottom: _photos.length < 2
          ? null
          : Row(
              children: [
                Expanded(
                  child: BigButton('이전', icon: Icons.arrow_back, outlined: true, onTap: () => _move(-1)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: BigButton('다음', icon: Icons.arrow_forward, color: C.menuPhotos, onTap: () => _move(1)),
                ),
              ],
            ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            Expanded(
              child: GestureDetector(
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (_photos.length > 1 && v.abs() > 200) _move(v < 0 ? 1 : -1);
                },
                behavior: HitTestBehavior.opaque,
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: C.line),
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: const [BoxShadow(color: Color(0x2412301F), blurRadius: 18, offset: Offset(0, 6))],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: FamilyPhoto(p, key: ValueKey(p.id)),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _caption(
              Column(
                children: [
                  if (p.year.isNotEmpty)
                    Text(
                      p.year,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: C.accent),
                    ),
                  Text(
                    p.caption,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 30, height: 1.3, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}
