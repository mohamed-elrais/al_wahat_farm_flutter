import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/core/l10n/domain_labels.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/media/photo_links.dart';
import 'package:al_wahat_farm_flutter/core/media/stored_photo.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/tree_photo.dart';
import 'package:flutter/material.dart';

/// Every photo of one tree, newest first under date headings; a tap opens
/// them full screen to swipe through (TREES_AND_WALK_PLAN.md).
class TreePhotosScreen extends StatefulWidget {
  const TreePhotosScreen({
    required this.treeCode,
    required this.load,
    this.initial,
    this.links,
    super.key,
  });

  final String treeCode;
  final Future<List<TreePhoto>> Function() load;

  /// An already started load, such as the tree sheet's count.
  final Future<List<TreePhoto>>? initial;

  /// Defaults to the app's shared links (none in widget tests).
  final PhotoLinkProvider? links;

  @override
  State<TreePhotosScreen> createState() => _TreePhotosScreenState();
}

class _TreePhotosScreenState extends State<TreePhotosScreen> {
  late Future<List<TreePhoto>> _photos = widget.initial ?? widget.load();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.treePhotosTitle(widget.treeCode))),
      body: FutureBuilder<List<TreePhoto>>(
        future: _photos,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(Icons.cloud_off,
                        size: 40, color: AppColors.muted),
                    const SizedBox(height: 10),
                    Text(
                      l10n.treePhotosLoadFailed,
                      key: const Key('tree-photos-failed'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      key: const Key('tree-photos-retry'),
                      onPressed: () {
                        final next = widget.load();
                        setState(() {
                          _photos = next;
                        });
                      },
                      icon: const Icon(Icons.refresh),
                      label: Text(l10n.commonRetry),
                    ),
                  ],
                ),
              ),
            );
          }
          final photos = snapshot.data ?? const <TreePhoto>[];
          if (photos.isEmpty) {
            return Center(
              child:
                  Text(l10n.treePhotosNone, key: const Key('tree-photos-none')),
            );
          }
          return _Grid(
            photos: photos,
            links: widget.links,
            onOpen: (index) => Navigator.of(context).push(
              MaterialPageRoute<void>(
                fullscreenDialog: true,
                builder: (_) => TreePhotoViewer(
                  photos: photos,
                  initialIndex: index,
                  links: widget.links,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.photos, required this.onOpen, this.links});

  final List<TreePhoto> photos;
  final ValueChanged<int> onOpen;
  final PhotoLinkProvider? links;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final material = MaterialLocalizations.of(context);
    // Photos arrive newest first; one heading per day.
    final days = <String, List<int>>{};
    for (var index = 0; index < photos.length; index++) {
      final at = photos[index].takenAt?.toLocal();
      final day = at == null ? '' : material.formatFullDate(at);
      days.putIfAbsent(day, () => <int>[]).add(index);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 6.0;
        const padding = 16.0;
        final columns = (constraints.maxWidth / 130).floor().clamp(3, 6);
        final size =
            (constraints.maxWidth - padding * 2 - gap * (columns - 1)) /
                columns;
        return ListView(
          key: const Key('tree-photos-grid'),
          padding: const EdgeInsets.fromLTRB(padding, 12, padding, 32),
          children: <Widget>[
            Text(
              l10n.treePhotosCount(photos.length),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.muted,
                  ),
            ),
            for (final entry in days.entries) ...<Widget>[
              const SizedBox(height: 14),
              Text(
                entry.key.isEmpty ? l10n.treePhotoUndated : entry.key,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: gap,
                runSpacing: gap,
                children: <Widget>[
                  for (final index in entry.value)
                    _Tile(
                      photo: photos[index],
                      size: size,
                      links: links,
                      onTap: () => onOpen(index),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.photo,
    required this.size,
    required this.onTap,
    this.links,
  });

  final TreePhoto photo;
  final double size;
  final VoidCallback onTap;
  final PhotoLinkProvider? links;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final placeholder = Material(
      color: const Color(0xFFF1EADC),
      borderRadius: BorderRadius.circular(size * 0.18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(size * 0.18),
        child: SizedBox.square(
          dimension: size,
          child: const Icon(Icons.photo_outlined, color: AppColors.muted),
        ),
      ),
    );
    final issueType = photo.issueType;
    return Semantics(
      button: true,
      label:
          treePhotoDescription(l10n, MaterialLocalizations.of(context), photo),
      excludeSemantics: true,
      child: SizedBox.square(
        key: Key('tree-photo-${photo.id}'),
        dimension: size,
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: StoredPhoto(
                path: photo.storagePath,
                size: size,
                links: links,
                fallback: placeholder,
                onTap: onTap,
              ),
            ),
            PositionedDirectional(
              start: 4,
              bottom: 4,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.9),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    issueType?.visual.icon ?? _sourceIcon(photo.source),
                    size: 15,
                    color: issueType?.visual.color ?? AppColors.green,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _sourceIcon(TreePhotoSource source) => switch (source) {
      TreePhotoSource.inspection => Icons.fact_check_outlined,
      TreePhotoSource.issue => Icons.report_outlined,
      TreePhotoSource.task => Icons.task_alt,
    };

String _sourceLabel(AppLocalizations l10n, TreePhotoSource source) =>
    switch (source) {
      TreePhotoSource.inspection => l10n.treePhotoSourceInspection,
      TreePhotoSource.issue => l10n.treePhotoSourceIssue,
      TreePhotoSource.task => l10n.treePhotoSourceTask,
    };

/// "Inspection · Yellow leaves · Ahmed · 19 Oct 2026": where the photo came
/// from, what it shows, who took it and when.
String treePhotoDescription(
  AppLocalizations l10n,
  MaterialLocalizations material,
  TreePhoto photo,
) {
  final takenAt = photo.takenAt?.toLocal();
  return <String>[
    _sourceLabel(l10n, photo.source),
    if (photo.issueType case final type?) type.localizedLabel(l10n),
    if (photo.takenBy case final name?) name,
    if (takenAt != null) material.formatShortDate(takenAt),
  ].join(' · ');
}

/// The tree's photos full screen: swipe between them, pinch to zoom.
class TreePhotoViewer extends StatefulWidget {
  const TreePhotoViewer({
    required this.photos,
    required this.initialIndex,
    this.links,
    super.key,
  });

  final List<TreePhoto> photos;
  final int initialIndex;
  final PhotoLinkProvider? links;

  @override
  State<TreePhotoViewer> createState() => _TreePhotoViewerState();
}

class _TreePhotoViewerState extends State<TreePhotoViewer> {
  late final PageController _pages =
      PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final photo = widget.photos[_index];
    final links = widget.links ?? R2PhotoLinks.shared();
    return Scaffold(
      key: const Key('tree-photo-viewer'),
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          l10n.treePhotoCounter(_index + 1, widget.photos.length),
          key: const Key('tree-photo-counter'),
        ),
        leading: IconButton(
          tooltip: l10n.commonBack,
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: PageView.builder(
              key: const Key('tree-photo-pages'),
              controller: _pages,
              itemCount: widget.photos.length,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (context, index) => _Page(
                path: widget.photos[index].storagePath,
                links: links,
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    treePhotoDescription(
                      l10n,
                      MaterialLocalizations.of(context),
                      photo,
                    ),
                    key: const Key('tree-photo-description'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (photo.caption case final caption?) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      caption,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.path, required this.links});

  final String path;
  final PhotoLinkProvider? links;

  @override
  Widget build(BuildContext context) {
    final links = this.links;
    if (links == null) {
      return const Center(
        child: Icon(Icons.photo_outlined, color: Colors.white54, size: 48),
      );
    }
    return FutureBuilder<String>(
      future: links.urlForPath(path),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                context.l10n.photoLoadFailed,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          );
        }
        final url = snapshot.data;
        if (url == null) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }
        return InteractiveViewer(
          minScale: 1,
          maxScale: 6,
          child: Center(
            child: Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white54,
                size: 48,
              ),
            ),
          ),
        );
      },
    );
  }
}
