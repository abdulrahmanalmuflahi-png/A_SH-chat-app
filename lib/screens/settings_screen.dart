import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../l10n/translations.dart';
import '../services/presence_service.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    await PresenceService.instance.setOnline(false);
    await FirebaseAuth.instance.signOut();
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLanguage.t('settings')),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // ── Language ────────────────────────────────────────────────────────
          _SectionTitle(AppLanguage.t('choose_language')),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _LangCard(
                  flag: '🇺🇸',
                  label: AppLanguage.t('english'),
                  code: 'en',
                  scheme: scheme,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _LangCard(
                  flag: '🇸🇦',
                  label: AppLanguage.t('arabic'),
                  code: 'ar',
                  scheme: scheme,
                ),
              ),
            ],
          ),

          const SizedBox(height: 36),

          // ── Account ─────────────────────────────────────────────────────────
          _SectionTitle('Account'),
          const SizedBox(height: 10),
          Card(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.withAlpha(20),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.logout_rounded, color: Colors.red),
              ),
              title: Text(
                AppLanguage.t('logout'),
                style: const TextStyle(
                    color: Colors.red, fontWeight: FontWeight.w600),
              ),
              trailing:
                  const Icon(Icons.chevron_right, color: Colors.red),
              onTap: () => _logout(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Text(
      title.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.1,
          ),
    );
  }
}

class _LangCard extends StatelessWidget {
  final String flag;
  final String label;
  final String code;
  final ColorScheme scheme;

  const _LangCard({
    required this.flag,
    required this.label,
    required this.code,
    required this.scheme,
  });

  @override
  Widget build(BuildContext context) {
    // Rebuild when language changes via notifier
    return ValueListenableBuilder<String>(
      valueListenable: AppLanguage.notifier,
      builder: (_, lang, __) {
        final selected = lang == code;
        return GestureDetector(
          onTap: () => AppLanguage.setLanguage(code),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding:
                const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
            decoration: BoxDecoration(
              color: selected
                  ? scheme.primary
                  : scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? scheme.primary : Colors.transparent,
                width: 2,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(flag, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: selected ? Colors.white : scheme.onSurface,
                    ),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.check_circle_rounded,
                      color: Colors.white, size: 16),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
