// P-18.5 – Fotoğraf alanı ve gösterimi
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../data/fault_photo_repository.dart';
import '../providers/fault_photo_providers.dart';

const double _tileSize = 96;

/// Optional photos of the create form.
class FaultPhotoField extends ConsumerStatefulWidget {
  const FaultPhotoField({
    super.key,
    required this.photos,
    required this.enabled,
    required this.onPreparing,
    required this.onChanged,
  });

  final List<Uint8List> photos;
  final bool enabled;

  /// True from opening the picker until its photos are ready.
  final ValueChanged<bool> onPreparing;
  final ValueChanged<List<Uint8List>> onChanged;

  @override
  ConsumerState<FaultPhotoField> createState() => _FaultPhotoFieldState();
}

class _FaultPhotoFieldState extends ConsumerState<FaultPhotoField> {
  bool _busy = false;
  String? _error;

  int get _room => FaultPhotoRepository.maxPhotos - widget.photos.length;

  @override
  void initState() {
    super.initState();
    _add(() => ref.read(faultPhotoPickerProvider).recover(), quiet: true);
  }

  Future<void> _add(
    Future<List<Uint8List>> Function() pick, {
    bool quiet = false,
  }) async {
    if (_busy) return;
    if (!quiet) {
      setState(() {
        _busy = true;
        _error = null;
      });
      widget.onPreparing(true);
    }
    try {
      final picked = await pick();
      if (mounted && picked.isNotEmpty) {
        widget.onChanged([...widget.photos, ...picked.take(_room)]);
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted && !quiet) {
        setState(() => _busy = false);
        widget.onPreparing(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canAdd = widget.enabled && !_busy && _room > 0;
    void pick(bool camera) => _add(
      () =>
          ref.read(faultPhotoPickerProvider).pick(camera: camera, limit: _room),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'İsteğe bağlı, en fazla ${FaultPhotoRepository.maxPhotos} fotoğraf. '
          'Gönderilen fotoğraf sonradan silinemez.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: Spacing.sm),
        if (widget.photos.isNotEmpty) ...[
          Wrap(
            spacing: Spacing.sm,
            runSpacing: Spacing.sm,
            children: [
              for (final (i, jpeg) in widget.photos.indexed)
                Stack(
                  children: [
                    _Thumbnail(jpeg: jpeg, number: i + 1),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: IconButton.filled(
                        tooltip: '${i + 1}. fotoğrafı kaldır',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: widget.enabled
                            ? () => widget.onChanged(
                                [...widget.photos]..removeAt(i),
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
        ],
        Wrap(
          spacing: Spacing.sm,
          runSpacing: Spacing.sm,
          children: [
            OutlinedButton.icon(
              onPressed: canAdd ? () => pick(true) : null,
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Fotoğraf çek'),
            ),
            OutlinedButton.icon(
              onPressed: canAdd ? () => pick(false) : null,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Galeriden seç'),
            ),
          ],
        ),
        if (_busy) ...[
          const SizedBox(height: Spacing.sm),
          const LinearProgressIndicator(
            semanticsLabel: 'Fotoğraf hazırlanıyor',
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: Spacing.sm),
          ErrorBanner(_error!),
        ],
      ],
    );
  }
}

/// Photos on a detail page. Each loads on its own after the page is shown.
class FaultPhotoSection extends StatelessWidget {
  const FaultPhotoSection({
    super.key,
    required this.faultId,
    required this.count,
    this.canUpload = false,
  });

  final String faultId;
  final int count;

  /// The reporter may still send a photo that never arrived.
  final bool canUpload;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Fotoğraflar', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: Spacing.sm),
      Wrap(
        spacing: Spacing.sm,
        runSpacing: Spacing.sm,
        children: [
          for (var slot = 1; slot <= count; slot++)
            _PhotoTile(
              photo: (faultId: faultId, slot: slot),
              canUpload: canUpload,
            ),
        ],
      ),
    ],
  );
}

class _PhotoTile extends ConsumerWidget {
  const _PhotoTile({required this.photo, required this.canUpload});

  final FaultPhotoKey photo;
  final bool canUpload;

  Future<void> _pickAgain(BuildContext context, WidgetRef ref) async {
    final uploads = ref.read(faultPhotoUploadsProvider.notifier);
    try {
      final picked = await ref
          .read(faultPhotoPickerProvider)
          .pick(camera: false, limit: 1);
      if (picked.isNotEmpty) await uploads.send(photo, picked.first);
    } on AppException catch (e) {
      if (context.mounted) showErrorSnackBar(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upload = ref.watch(
      faultPhotoUploadsProvider.select((uploads) => uploads[photo]),
    );
    switch (upload?.status) {
      case PhotoUploadStatus.sending:
        return Stack(
          alignment: Alignment.center,
          children: [
            _Thumbnail(jpeg: upload!.jpeg, number: photo.slot),
            const CircularProgressIndicator(
              semanticsLabel: 'Fotoğraf gönderiliyor',
            ),
          ],
        );
      case PhotoUploadStatus.failed:
        return _Notice(
          icon: Icons.refresh,
          text: 'Gönderilemedi. Tekrar dene',
          tooltip: upload!.error?.message,
          onTap: () =>
              ref.read(faultPhotoUploadsProvider.notifier).retry(photo),
        );
      case PhotoUploadStatus.done:
        return _Thumbnail(jpeg: upload!.jpeg, number: photo.slot, opens: true);
      case null:
    }
    return ref
        .watch(faultPhotoProvider(photo))
        .when(
          skipLoadingOnRefresh: false,
          loading: () => const _Frame(
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Fotoğraf yükleniyor',
              ),
            ),
          ),
          error: (e, _) => _Notice(
            icon: Icons.refresh,
            text: 'Açılamadı. Tekrar dene',
            tooltip: mapFirestoreError(e).message,
            onTap: () => ref.invalidate(faultPhotoProvider(photo)),
          ),
          data: (jpeg) => jpeg != null
              ? _Thumbnail(jpeg: jpeg, number: photo.slot, opens: true)
              : canUpload
              ? _Notice(
                  icon: Icons.add_photo_alternate_outlined,
                  text: 'Gelmedi. Yeniden seç',
                  onTap: () => _pickAgain(context, ref),
                )
              : const _Notice(
                  icon: Icons.image_not_supported_outlined,
                  text: 'Henüz gelmedi',
                ),
        );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      // Taller only when large text needs it.
      constraints: const BoxConstraints(
        minWidth: _tileSize,
        maxWidth: _tileSize,
        minHeight: _tileSize,
      ),
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(Radii.control),
      ),
      child: child,
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.text,
    this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final String text;
  final String? tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip ?? text,
    child: _Frame(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon),
              const SizedBox(height: Spacing.xs),
              Text(
                text,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    required this.jpeg,
    required this.number,
    this.opens = false,
  });

  final Uint8List jpeg;
  final int number;
  final bool opens;

  @override
  Widget build(BuildContext context) {
    final image = Image.memory(
      jpeg,
      width: _tileSize,
      height: _tileSize,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      // Decode at thumbnail size, not at full size, to save memory.
      cacheWidth: (_tileSize * MediaQuery.devicePixelRatioOf(context)).round(),
      semanticLabel: '$number. arıza fotoğrafı',
      errorBuilder: (_, _, _) => const SizedBox.square(
        dimension: _tileSize,
        child: Icon(Icons.broken_image_outlined),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.control),
      child: !opens
          ? image
          : Material(
              child: InkWell(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (_) => _FullPhoto(jpeg: jpeg, number: number),
                ),
                child: image,
              ),
            ),
    );
  }
}

class _FullPhoto extends StatelessWidget {
  const _FullPhoto({required this.jpeg, required this.number});
  final Uint8List jpeg;
  final int number;

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    backgroundColor: Colors.black,
    child: Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(
            maxScale: 5,
            child: Image.memory(
              jpeg,
              semanticLabel: '$number. arıza fotoğrafı, büyük',
            ),
          ),
        ),
        Positioned(
          top: Spacing.sm,
          right: Spacing.sm,
          child: SafeArea(
            child: IconButton.filled(
              tooltip: 'Kapat',
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      ],
    ),
  );
}
