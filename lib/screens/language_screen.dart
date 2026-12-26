import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/language.dart';
import '../state/providers.dart';
import '../widgets/ribbon.dart';

/// Asks once which language to use. Written in both, for obvious reasons.
class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    Widget choice(Language language, String name, String app) => Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setLanguage(ref, language),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 2),
                    Text(
                      app,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      body: DotGrid(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'কোন ভাষায় দেখতে চান?',
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Which language do you want?',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 28),
                    choice(Language.bangla, 'বাংলা', 'খরচের খাতা'),
                    const SizedBox(height: 12),
                    choice(Language.english, 'English', 'Money Tracker'),
                    const SizedBox(height: 20),
                    Text(
                      'পরে সেটিংস থেকে বদলানো যাবে।\n'
                      'You can change this later in Settings.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
