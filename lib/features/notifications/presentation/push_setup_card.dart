import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/push_controller.dart';
import 'package:flutter/material.dart';

/// "Turn on notifications" for this phone. Hidden once pushes are on or when
/// the device can't receive them. With [showHelp], also explains the cases
/// only the person can fix (iPhone outside the home-screen app, or
/// notifications blocked in settings).
class PushSetupCard extends StatelessWidget {
  const PushSetupCard({this.controller, this.showHelp = false, super.key});

  final PushController? controller;
  final bool showHelp;

  @override
  Widget build(BuildContext context) {
    final controller = this.controller ?? PushScope.maybeOf(context);
    if (controller == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final l10n = context.l10n;
        final state = controller.state;
        switch (state) {
          case PushState.unsupported:
          case PushState.on:
            return const SizedBox.shrink();
          case PushState.needsInstall:
          case PushState.denied:
            if (!showHelp) return const SizedBox.shrink();
            return _Frame(
              key: const Key('push-help-card'),
              icon: Icons.notifications_off_outlined,
              color: AppColors.muted,
              children: <Widget>[
                Text(state == PushState.denied
                    ? l10n.pushDenied
                    : l10n.pushNeedsInstall),
              ],
            );
          case PushState.off:
          case PushState.working:
          case PushState.failed:
            return _Frame(
              key: const Key('push-setup-card'),
              icon: Icons.notifications_active_outlined,
              color: AppColors.green,
              children: <Widget>[
                Text(l10n.pushCardTitle,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(l10n.pushCardBody,
                    style: Theme.of(context).textTheme.bodySmall),
                if (state == PushState.failed) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    l10n.pushFailed,
                    style: const TextStyle(
                      color: AppColors.issue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                FilledButton.icon(
                  key: const Key('push-turn-on'),
                  onPressed:
                      state == PushState.working ? null : controller.turnOn,
                  icon: state == PushState.working
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.notifications_active_outlined),
                  label: Text(l10n.pushTurnOn),
                ),
              ],
            );
        }
      },
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({
    required this.icon,
    required this.color,
    required this.children,
    super.key,
  });

  final IconData icon;
  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: WahatCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, color: color, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ],
          ),
        ),
      );
}
