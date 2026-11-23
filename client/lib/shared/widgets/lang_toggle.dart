import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/di/providers.dart';
import '../../core/theme/gov_theme.dart';
import '../../l10n/app_localizations.dart';

/// EN ⇄ MY toggle. One tap flips [localeProvider] and every localized
/// widget rebuilds; the choice persists across restarts.
class LangToggle extends ConsumerWidget {
  final bool compact;
  const LangToggle({super.key, this.compact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(localeProvider);
    final l10n = AppLocalizations.of(context)!;
    final t = context.gov;
    return InkWell(
      onTap: () => ref.read(localeProvider.notifier).toggle(),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          border: Border.all(color: t.border),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.translate_rounded, size: 14, color: t.ink3),
            const SizedBox(width: 4),
            Text(
              code == 'en' ? 'မြန်မာ' : 'EN',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: t.ink2),
            ),
            if (!compact) ...[
              const SizedBox(width: 4),
              Text(l10n.langName, style: TextStyle(fontSize: 11, color: t.ink3)),
            ],
          ],
        ),
      ),
    );
  }
}
