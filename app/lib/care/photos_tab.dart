import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mam/care/care_cubit.dart';
import 'package:mam/core/api.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/theme.dart';
import 'package:mam/mom/photos_page.dart';
import 'package:material_ui/material_ui.dart';

class PhotosTab extends StatelessWidget {
  const new({super.key});

  Future<void> _add(BuildContext context) async {
    final Uint8List bytes;
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      bytes = await file.readAsBytes();
    } on Exception {
      if (context.mounted) toast(context, '사진을 열지 못했어요. 다른 사진을 골라 주세요.');
      return;
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _PhotoFormPage(bytes)));
  }

  Future<void> _remove(BuildContext context, Photo p) async {
    if (!await confirm(context, title: '이 사진을 지울까요?', body: p.caption, yes: '지우기', danger: true) || !context.mounted) {
      return;
    }
    try {
      await context.read<CareCubit>().removePhoto(p.id);
    } on ApiException catch (e) {
      if (context.mounted) toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = context.watch<CareCubit>().state.info!.photos;
    return Centered(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            sliver: SliverToBoxAdapter(
              child: FilledButton.icon(
                onPressed: () => unawaited(_add(context)),
                icon: const Icon(Icons.add_a_photo),
                label: const Text('사진 넣기'),
              ),
            ),
          ),
          if (photos.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  '가족, 고향, 여행 사진을 넣고\n누구와 어디인지 적어 주세요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, height: 1.6),
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 260,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                mainAxisExtent: 190 + MediaQuery.textScalerOf(context).scale(66),
              ),
              itemCount: photos.length,
              itemBuilder: (context, i) {
                final p = photos[i];
                return Material(
                  color: Colors.white,
                  shape: cardShape,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: FamilyPhoto(p, fit: BoxFit.cover)),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 0, 4),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: MediaQuery.textScalerOf(context).scale(66)),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  WordText.join([if (p.year.isNotEmpty) p.year, p.caption].join('\n')),
                                  semanticsLabel: '${p.year} ${p.caption}',
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w700),
                                ),
                              ),
                              IconButton(
                                tooltip: '사진 지우기',
                                onPressed: () => unawaited(_remove(context, p)),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

class _PhotoFormPage extends StatefulWidget {
  const new(this.bytes);
  final Uint8List bytes;
  @override
  State<_PhotoFormPage> createState() => _PhotoFormPageState();
}

class _PhotoFormPageState extends State<_PhotoFormPage> {
  final _caption = TextEditingController();
  final _year = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _caption.dispose();
    _year.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<CareCubit>().addPhoto(widget.bytes, _caption.text, _year.text);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('사진 넣기')),
    body: Centered(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: Image.memory(widget.bytes, semanticLabel: '고른 사진'),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _caption,
            maxLength: 100,
            decoration: const InputDecoration(labelText: '누구와 어디인가요?', hintText: '예: 큰딸 미영이와 경주에서'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _year,
            maxLength: 20,
            decoration: const InputDecoration(labelText: '언제인가요? (없어도 돼요)', hintText: '예: 1985년 봄'),
          ),
          if (_error != null)
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: const TextStyle(fontSize: 17, color: C.danger, fontWeight: FontWeight.w700),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : () => unawaited(_save()), child: Text(_busy ? '올리고 있어요' : '저장')),
        ],
      ),
    ),
  );
}
