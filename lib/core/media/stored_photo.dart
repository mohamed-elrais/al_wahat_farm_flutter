import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/media/photo_links.dart';
import 'package:flutter/material.dart';

/// A stored photo (task, issue or inspection evidence) as a rounded square,
/// or [fallback] while it loads, when there is none, or when it fails.
class StoredPhoto extends StatelessWidget {
  const StoredPhoto({
    required this.path,
    required this.fallback,
    this.size = 56,
    this.links,
    this.onTap,
    this.semanticLabel,
    super.key,
  });

  final String? path;
  final Widget fallback;
  final double size;

  /// Defaults to the app's shared links (none in widget tests).
  final PhotoLinkProvider? links;

  /// Called when the photo itself is tapped; defaults to a zoomable view.
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final path = this.path;
    final provider = links ?? R2PhotoLinks.shared();
    if (path == null || provider == null) return fallback;
    return FutureBuilder<String>(
      future: provider.urlForPath(path),
      builder: (context, snapshot) {
        final url = snapshot.data;
        if (url == null) return fallback;
        final radius = BorderRadius.circular(size * 0.18);
        return InkWell(
          onTap: onTap ??
              () => showStoredPhoto(
                    context,
                    path: path,
                    title: semanticLabel,
                    links: provider,
                  ),
          borderRadius: radius,
          child: ClipRRect(
            borderRadius: radius,
            child: Image.network(
              url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              semanticLabel: semanticLabel,
              errorBuilder: (_, __, ___) => fallback,
            ),
          ),
        );
      },
    );
  }
}

/// Full-screen, zoomable view of a stored photo.
Future<void> showStoredPhoto(
  BuildContext context, {
  required String path,
  String? title,
  PhotoLinkProvider? links,
}) {
  final provider = links ?? R2PhotoLinks.shared();
  if (provider == null) return Future<void>.value();
  return Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) => Scaffold(
        key: const Key('stored-photo-viewer'),
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: title == null ? null : Text(title),
          leading: IconButton(
            tooltip: context.l10n.commonBack,
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: FutureBuilder<String>(
          future: provider.urlForPath(path),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Text(
                  context.l10n.photoLoadFailed,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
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
              child: Center(child: Image.network(url, fit: BoxFit.contain)),
            );
          },
        ),
      ),
    ),
  );
}
