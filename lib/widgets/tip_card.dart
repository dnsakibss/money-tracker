import 'package:material_ui/material_ui.dart';

import '../logic/tips.dart';

class TipCard extends StatelessWidget {
  const TipCard(this.tip, {super.key});

  final Tip tip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (icon, color) = switch (tip.tone) {
      TipTone.warning => (Icons.warning_amber, colors.error),
      TipTone.idea => (Icons.lightbulb_outline, colors.tertiary),
      TipTone.good => (Icons.check_circle_outline, colors.primary),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tip.title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(tip.body, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
