import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../config.dart';
import 'theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final services = AppServices.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([services.storage, services.purchases]),
      builder: (context, _) {
        final storage = services.storage;
        final purchases = services.purchases;
        final theme = AlponaTheme.byId(storage.themeId);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Settings'),
            backgroundColor: theme.background,
            foregroundColor: theme.text,
            elevation: 0,
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _section('Theme', theme),
              SizedBox(
                height: 112,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final t in AlponaTheme.all)
                      _ThemeCard(
                        theme: t,
                        selected: t.id == storage.themeId,
                        onTap: () => storage.setTheme(t.id),
                      ),
                  ],
                ),
              ),
              _section('Play', theme),
              SwitchListTile(
                value: storage.sound,
                onChanged: storage.setSound,
                title: const Text('Sound effects'),
                secondary: const Icon(Icons.volume_up_rounded),
              ),
              SwitchListTile(
                value: storage.haptics,
                onChanged: storage.setHaptics,
                title: const Text('Vibration'),
                secondary: const Icon(Icons.vibration_rounded),
              ),
              _section('Ads', theme),
              if (storage.removeAds)
                const ListTile(
                  leading: Icon(Icons.check_circle_rounded,
                      color: Color(0xFF2E7D32)),
                  title: Text('Ads removed'),
                  subtitle: Text('Thank you for supporting Alpona Blocks!'),
                )
              else ...[
                ListTile(
                  leading: const Icon(Icons.block_rounded),
                  title: const Text('Remove ads'),
                  subtitle: Text(
                    purchases.available && purchases.priceLabel.isNotEmpty
                        ? 'One-time purchase · ${purchases.priceLabel}'
                        : 'One-time purchase',
                  ),
                  trailing: purchases.busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : FilledButton(
                          onPressed: purchases.available ? purchases.buy : null,
                          child: const Text('Buy'),
                        ),
                ),
                ListTile(
                  leading: const Icon(Icons.restore_rounded),
                  title: const Text('Restore purchase'),
                  onTap: purchases.available ? purchases.restore : null,
                ),
              ],
              if (purchases.message != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    purchases.message!,
                    style: TextStyle(color: theme.accent),
                  ),
                ),
              _section('Stats', theme),
              ListTile(
                leading: const Icon(Icons.emoji_events_rounded),
                title: const Text('Best score'),
                trailing: Text('${storage.highScore}',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              ListTile(
                leading: const Icon(Icons.sports_esports_rounded),
                title: const Text('Games played'),
                trailing: Text('${storage.gamesPlayed}',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              ListTile(
                leading: const Icon(Icons.view_week_rounded),
                title: const Text('Lines cleared'),
                trailing: Text('${storage.totalLines}',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              _section('About', theme),
              ListTile(
                leading: const Icon(Icons.privacy_tip_rounded),
                title: const Text('Privacy policy'),
                onTap: () => launchUrl(
                  Uri.parse(AppConfig.privacyUrl),
                  mode: LaunchMode.externalApplication,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.mail_rounded),
                title: const Text('Contact us'),
                subtitle: const Text(AppConfig.contactEmail),
                onTap: () => launchUrl(
                  Uri.parse('mailto:${AppConfig.contactEmail}'
                      '?subject=${Uri.encodeComponent('Alpona Blocks feedback')}'),
                ),
              ),
              const ListTile(
                leading: Icon(Icons.info_outline_rounded),
                title: Text('Version'),
                trailing: Text(AppConfig.version),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Center(
                  child: Text(
                    '© ${AppConfig.developer}',
                    style: TextStyle(color: theme.textDim, fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _section(String title, AlponaTheme theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: theme.accent,
          fontSize: 12,
          letterSpacing: 1.6,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.theme,
    required this.selected,
    required this.onTap,
  });

  final AlponaTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 130,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.background,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? theme.accent : theme.boardLine,
            width: selected ? 3 : 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Container(
                    width: 20,
                    height: 20,
                    margin: const EdgeInsets.only(right: 4),
                    decoration: BoxDecoration(
                      color: theme.pieces[i],
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
              ],
            ),
            const Spacer(),
            Text(
              theme.name,
              style: TextStyle(
                color: theme.text,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (selected)
              Text('Selected',
                  style: TextStyle(color: theme.accent, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
