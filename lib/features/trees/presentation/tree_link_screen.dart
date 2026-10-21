import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/widgets/paper_background.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_qr_repository.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/scanned_tree.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Opened by a printed tree label read with the phone's own camera
/// (`/t/<token>`, see tool/tree_labels). Looks the token up like the in-app
/// scanner and moves on to the tree; when that fails it says why and offers
/// the scanner.
class TreeLinkScreen extends StatefulWidget {
  const TreeLinkScreen({
    required this.token,
    this.repository,
    this.onTreeFound,
    super.key,
  });

  final String token;
  final TreeQrRepository? repository;
  final ValueChanged<ScannedTree>? onTreeFound;

  @override
  State<TreeLinkScreen> createState() => _TreeLinkScreenState();
}

class _TreeLinkScreenState extends State<TreeLinkScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _lookUp();
  }

  Future<void> _lookUp() async {
    final repository =
        widget.repository ?? SupabaseTreeQrRepository(Supabase.instance.client);
    String? error;
    try {
      final tree = await repository.scan(widget.token);
      if (!mounted) return;
      if (tree != null) {
        final onTreeFound = widget.onTreeFound;
        if (onTreeFound != null) {
          onTreeFound(tree);
        } else {
          context.go('/map/tree/${tree.id}');
        }
        return;
      }
      error = context.l10n.scanQrInactive;
    } on OperationFailure catch (failure) {
      error = failure.message;
    } catch (_) {
      if (!mounted) return;
      error = context.l10n.scanOffline;
    }
    if (mounted) setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return Scaffold(
      body: PaperBackground(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (error == null) ...<Widget>[
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(context.l10n.scanLookingUp, textAlign: TextAlign.center),
                ] else ...<Widget>[
                  Text(
                    error,
                    key: const Key('tree-link-error'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    key: const Key('tree-link-scan'),
                    onPressed: () => context.go('/scan'),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: Text(context.l10n.scanLinkTryScanner),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
