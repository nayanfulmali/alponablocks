import 'dart:math';

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../config.dart';
import '../game/game_controller.dart';
import 'banner_slot.dart';
import 'game_screen.dart';
import 'painters.dart';
import 'settings_screen.dart';
import 'theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin;
  bool _askedTutorial = false;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 40),
    )..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_askedTutorial) return;
    _askedTutorial = true;
    final storage = AppServices.of(context).storage;
    if (!storage.seenTutorial) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showHowToPlay(markSeen: true);
      });
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  Future<void> _showHowToPlay({bool markSeen = false}) async {
    final services = AppServices.of(context);
    if (markSeen) await services.storage.setSeenTutorial();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('How to play'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('1.  Drag a block from the bottom onto the board.'),
            SizedBox(height: 8),
            Text('2.  Fill a full row or column to clear it.'),
            SizedBox(height: 8),
            Text('3.  Clear lines on back-to-back moves for a streak bonus.'),
            SizedBox(height: 8),
            Text('4.  Blocks cannot be turned. The game is over when no '
                'block fits.'),
            SizedBox(height: 12),
            Text(
              'Every set of blocks can always be placed, so plan ahead and '
              'keep space open.',
              style: TextStyle(fontStyle: FontStyle.italic),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _play(GameMode mode, {bool resume = false}) {
    AppServices.of(context).sfx.tap();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(mode: mode, resume: resume),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = AppServices.of(context);
    return ListenableBuilder(
      listenable: services.storage,
      builder: (context, _) {
        final storage = services.storage;
        final theme = AlponaTheme.byId(storage.themeId);
        final hasSaved = storage.savedGame != null;
        final today = DateTime.now();
        final dailyDone = storage.dailyDone(today);
        final logoSize = min(MediaQuery.of(context).size.height * 0.17, 150.0);

        return Scaffold(
          body: CustomPaint(
            painter: AlponaBackgroundPainter(theme),
            child: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, cons) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints:
                              BoxConstraints(minHeight: cons.maxHeight),
                          child: IntrinsicHeight(
                            child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'How to play',
                          onPressed: _showHowToPlay,
                          icon: Icon(Icons.help_outline_rounded,
                              color: theme.text),
                        ),
                        IconButton(
                          tooltip: 'Settings',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const SettingsScreen(),
                            ),
                          ),
                          icon: Icon(Icons.settings_rounded, color: theme.text),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ),
                  ),
                  const Spacer(),
                  AnimatedBuilder(
                    animation: _spin,
                    builder: (context, child) => Transform.rotate(
                      angle: _spin.value * 2 * pi,
                      child: child,
                    ),
                    child: SizedBox(
                      width: logoSize,
                      height: logoSize,
                      child: CustomPaint(painter: LogoPainter(theme)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Alpona Blocks',
                    style: TextStyle(
                      color: theme.text,
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'A calm puzzle woven from Bengali folk art',
                    style: TextStyle(color: theme.textDim, fontSize: 14),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.emoji_events_rounded,
                          color: theme.accent, size: 22),
                      const SizedBox(width: 6),
                      Text(
                        'Best  ${storage.highScore}',
                        style: TextStyle(
                          color: theme.text,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  _BigButton(
                    label: hasSaved ? 'Continue' : 'Play',
                    icon: Icons.play_arrow_rounded,
                    filled: true,
                    theme: theme,
                    onTap: () => _play(GameMode.classic, resume: hasSaved),
                  ),
                  if (hasSaved) const SizedBox(height: 12),
                  if (hasSaved)
                    _BigButton(
                      label: 'New game',
                      icon: Icons.add_rounded,
                      filled: false,
                      theme: theme,
                      onTap: () async {
                        await storage.clearSavedGame();
                        if (mounted) _play(GameMode.classic);
                      },
                    ),
                  const SizedBox(height: 12),
                  _BigButton(
                    label: dailyDone
                        ? 'Daily Challenge  ·  best ${storage.dailyBest(today)}'
                        : 'Daily Challenge',
                    icon: Icons.local_florist_rounded,
                    filled: false,
                    theme: theme,
                    onTap: () => _play(GameMode.daily),
                  ),
                  if (storage.dailyStreak > 1)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        '${storage.dailyStreak}-day streak',
                        style: TextStyle(
                            color: theme.accent, fontWeight: FontWeight.w700),
                      ),
                    ),
                  const SizedBox(height: 22),
                  Text(
                    '${AppConfig.appName} · ${AppConfig.developer}',
                    style: TextStyle(color: theme.textDim, fontSize: 11),
                  ),
                  const SizedBox(height: 10),
                ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const BannerSlot(),
                  const SizedBox(height: 6),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({
    required this.label,
    required this.icon,
    required this.filled,
    required this.theme,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool filled;
  final AlponaTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final width = min(MediaQuery.of(context).size.width - 64, 320.0);
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 24),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
    return SizedBox(
      width: width,
      height: 54,
      child: filled
          ? FilledButton(
              onPressed: onTap,
              style: FilledButton.styleFrom(
                backgroundColor: theme.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
              child: child,
            )
          : OutlinedButton(
              onPressed: onTap,
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.text,
                side: BorderSide(color: theme.accent, width: 2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
              child: child,
            ),
    );
  }
}
