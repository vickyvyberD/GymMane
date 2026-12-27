import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/l10n.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';
import 'needs_screen.dart';

const kHelplineUrl = 'https://findahelpline.com';

class SupportPage extends StatelessWidget {
  const SupportPage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: fit,
    builder: (context, _) {
      final gc = context.gc;
      final title = AppTheme.f(17, weight: FontWeight.w800, color: gc.text, height: 1.25);
      final body = AppTheme.f(15, weight: FontWeight.w500, color: gc.text, height: 1.45);
      Widget block(List<Widget> children, {bool first = false}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        decoration: BoxDecoration(
          color: gc.bgRaised,
          borderRadius: BorderRadius.circular(24),
          border: first ? Border.all(color: gc.text, width: 1.6) : null,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
      return EnglishPart(child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          block(first: true, [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(PhosphorIconsFill.phoneCall, size: 21, color: gc.text),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(header: true, child: Text(t.supportNowTitle, style: title)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(t.supportNow, style: body),
          ]),
          block([
            Semantics(header: true, child: Text(t.supportTalkTitle, style: title)),
            const SizedBox(height: 8),
            Text(t.supportTalk, style: body),
            const SizedBox(height: 14),
            PrimaryButton(label: t.supportOpen, onTap: () => openNeedLink(context, kHelplineUrl)),
            const SizedBox(height: 14),
            Text(t.supportTrust, style: body.copyWith(color: gc.textSecondary)),
          ]),
          block([
            Semantics(header: true, child: Text(t.supportAppTitle, style: title)),
            const SizedBox(height: 8),
            Text(t.supportApp, style: body.copyWith(color: gc.textSecondary)),
            const SizedBox(height: 8),
            const StreakSwitch(),
          ]),
        ],
      ));
    },
  );
}
