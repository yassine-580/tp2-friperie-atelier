import 'package:material_ui/material_ui.dart';

import 'store.dart';

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

const gap = SizedBox(height: 16);

class AtelierBackdrop extends StatelessWidget {
  const AtelierBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              colors.primaryContainer.withValues(alpha: .42),
              colors.surface,
            ),
            colors.surface,
            Color.alphaBlend(
              colors.secondaryContainer.withValues(alpha: .36),
              colors.surface,
            ),
          ],
        ),
      ),
      child: child,
    );
  }
}

class AtelierWordmark extends StatelessWidget {
  const AtelierWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(
              Icons.checkroom_rounded,
              size: 19,
              color: colors.primary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        const Flexible(
          child: Text('Friperie Atelier', overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

class Pane extends StatelessWidget {
  const Pane({super.key, required this.child, this.width = 820});
  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: child,
      ),
    );
  }
}

class Heading extends StatelessWidget {
  const Heading(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.headlineLarge?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.1,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class StatusPane extends StatelessWidget {
  const StatusPane(this.label, {super.key, required this.icon});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(label, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

String snapshotError(AsyncSnapshot<Object?> snapshot) {
  final error = snapshot.error;
  return error is StoreException
      ? error.message
      : 'Impossible de charger les données.';
}
