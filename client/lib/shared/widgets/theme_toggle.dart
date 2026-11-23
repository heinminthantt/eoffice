import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/di/providers.dart';
import '../../core/theme/gov_theme.dart';

/// Light ⇄ dark toggle. Follows the OS until tapped; the choice persists.
class ThemeToggle extends ConsumerWidget {
  final bool compact;
  const ThemeToggle({super.key, this.compact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final dark = mode == ThemeMode.dark ||
        (mode == ThemeMode.system && MediaQuery.platformBrightnessOf(context) == Brightness.dark);
    final t = context.gov;
    return InkWell(
      onTap: () => ref.read(themeModeProvider.notifier).set(dark ? ThemeMode.light : ThemeMode.dark),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          border: Border.all(color: t.border),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 14, color: t.ink3),
            const SizedBox(width: 4),
            Text(
              dark ? 'Light' : 'Dark',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: t.ink2),
            ),
            if (!compact) ...[
              const SizedBox(width: 4),
              Text('mode', style: TextStyle(fontSize: 11, color: t.ink3)),
            ],
          ],
        ),
      ),
    );
  }
}
