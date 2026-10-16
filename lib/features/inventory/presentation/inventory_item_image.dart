import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/media/photo_links.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/features/inventory/domain/inventory_models.dart';
import 'package:flutter/material.dart';

/// An item's photo as a rounded square, or its category icon when it has no
/// photo (or the photo cannot load). A photo of the bag or bottle lets
/// workers who cannot read recognise the product.
class InventoryItemImage extends StatelessWidget {
  const InventoryItemImage({
    required this.item,
    required this.categoryCode,
    this.size = 40,
    this.links,
    this.onTap,
    super.key,
  });

  final InventoryItem item;
  final String? categoryCode;
  final double size;

  /// Defaults to the app's shared links (none in widget tests).
  final PhotoLinkProvider? links;

  /// Called when the photo itself is tapped (not the fallback icon).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fallback =
        OptionBadge(inventoryCategoryVisual(categoryCode), size: size);
    final path = item.imagePath;
    final provider = links ?? R2PhotoLinks.shared();
    if (path == null || provider == null) return fallback;
    return FutureBuilder<String>(
      future: provider.urlForPath(path),
      builder: (context, snapshot) {
        final url = snapshot.data;
        if (url == null) return fallback;
        final image = ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.22),
          child: Image.network(
            url,
            key: Key('inventory-photo-${item.id}'),
            width: size,
            height: size,
            fit: BoxFit.cover,
            semanticLabel: item.name,
            errorBuilder: (_, __, ___) => fallback,
          ),
        );
        if (onTap == null) return image;
        return InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(size * 0.22),
          child: image,
        );
      },
    );
  }
}

/// Full-screen, zoomable view of an item photo.
Future<void> showInventoryPhoto(
  BuildContext context, {
  required InventoryItem item,
  PhotoLinkProvider? links,
}) {
  final path = item.imagePath;
  final provider = links ?? R2PhotoLinks.shared();
  if (path == null || provider == null) return Future<void>.value();
  return Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) => Scaffold(
        key: const Key('inventory-photo-viewer'),
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(item.name),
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
              child: Center(
                child: Image.network(url, fit: BoxFit.contain),
              ),
            );
          },
        ),
      ),
    ),
  );
}
