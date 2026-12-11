import 'dart:math';

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../game/board.dart';
import '../game/game_controller.dart';
import '../services/storage.dart';
import 'banner_slot.dart';
import 'painters.dart';
import 'theme.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.mode, this.resume = false});

  final GameMode mode;
  final bool resume;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late GameController _game;
  late final AnimationController _fx;
  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _boardKey = GlobalKey();

  bool _initialised = false;
  int? _dragIndex;
  Offset _dragPoint = Offset.zero; // local to the stack
  GhostInfo? _ghost;
  bool _recorded = false;
  int _bestAtStart = 0;
  bool _newBest = false;
  int _totalLines = 0;
  String? _popup;
  int _shownEventId = 0;

  static const double _lift = 70; // keeps the piece above the finger

  @override
  void initState() {
    super.initState();
    _fx = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..value = 1.0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    final storage = AppServices.of(context).storage;
    final now = DateTime.now();
    _bestAtStart = widget.mode == GameMode.daily
        ? storage.dailyBest(now)
        : storage.highScore;

    GameController? restored;
    if (widget.resume && widget.mode == GameMode.classic) {
      final saved = storage.savedGame;
      if (saved != null) restored = GameController.fromJson(saved);
    }
    _game = restored ?? _newGame(now);
    _game.addListener(_onGameChanged);
  }

  GameController _newGame(DateTime now) {
    if (widget.mode == GameMode.daily) {
      final seed = int.parse(Storage.dayKey(now));
      return GameController(mode: GameMode.daily, dailySeed: seed);
    }
    return GameController();
  }

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _game.dispose();
    _fx.dispose();
    super.dispose();
  }

  // ---- Game events ------------------------------------------------------

  void _onGameChanged() {
    final services = AppServices.of(context);
    final e = _game.lastEvent;
    if (e != null && e.id != _shownEventId) {
      _shownEventId = e.id;
      if (e.lines > 0) {
        _totalLines += e.lines;
        if (e.perfect) {
          services.sfx.perfect();
        } else {
          services.sfx.clear(e.lines);
        }
        services.sfx.haptic(strong: true);
        _fx.forward(from: 0);
        _popup = e.perfect
            ? 'PERFECT!  +${e.gain}'
            : (e.streak > 1
                ? '${_praise(e.lines)}  x${e.streak}  +${e.gain}'
                : '${_praise(e.lines)}  +${e.gain}');
      } else {
        services.sfx.place();
        services.sfx.haptic();
        _popup = null;
      }
    }

    if (_game.gameOver) {
      if (!_recorded) _finishGame(services);
    } else if (widget.mode == GameMode.classic) {
      services.storage.saveGame(_game.toJson());
    }
    if (mounted) setState(() {});
  }

  String _praise(int lines) {
    if (lines >= 4) return 'INCREDIBLE';
    if (lines == 3) return 'AMAZING';
    if (lines == 2) return 'GREAT';
    return 'NICE';
  }

  Future<void> _finishGame(AppServices services) async {
    _recorded = true;
    services.sfx.gameOver();
    final storage = services.storage;
    await storage.clearSavedGame();
    if (widget.mode == GameMode.daily) {
      await storage.setDailyScore(DateTime.now(), _game.score);
      _newBest = _game.score > _bestAtStart;
    } else {
      _newBest = await storage.recordGame(_game.score, _totalLines);
    }
    if (mounted) setState(() {});
  }

  // ---- Dragging ---------------------------------------------------------

  Rect? _boardRect() {
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || stack == null || !box.hasSize) return null;
    final topLeft = stack.globalToLocal(box.localToGlobal(Offset.zero));
    return topLeft & box.size;
  }

  void _dragStart(int index, Offset global) {
    if (_game.gameOver || _game.tray[index] == null) return;
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (stack == null) return;
    AppServices.of(context).sfx.haptic();
    AppServices.of(context).sfx.pick();
    setState(() {
      _dragIndex = index;
      _dragPoint = stack.globalToLocal(global);
      _updateGhost();
    });
  }

  void _dragUpdate(Offset global) {
    if (_dragIndex == null) return;
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (stack == null) return;
    setState(() {
      _dragPoint = stack.globalToLocal(global);
      _updateGhost();
    });
  }

  void _dragEnd() {
    final index = _dragIndex;
    final ghost = _ghost;
    setState(() {
      _dragIndex = null;
      _ghost = null;
    });
    if (index == null) return;
    if (ghost != null && ghost.valid) {
      _game.tryPlace(index, ghost.row, ghost.col);
    } else if (ghost != null) {
      AppServices.of(context).sfx.invalid();
    }
  }

  /// Where the dragged piece would land, or null if it is nowhere near the
  /// board.
  void _updateGhost() {
    final index = _dragIndex;
    final rect = _boardRect();
    if (index == null || rect == null) {
      _ghost = null;
      return;
    }
    final piece = _game.tray[index];
    if (piece == null) {
      _ghost = null;
      return;
    }
    final cell = rect.width / Board.size;
    final topLeft = Offset(
      _dragPoint.dx - piece.cols * cell / 2,
      _dragPoint.dy - _lift - piece.rows * cell / 2,
    );
    final col = ((topLeft.dx - rect.left) / cell).round();
    final row = ((topLeft.dy - rect.top) / cell).round();
    final near = row > -piece.rows &&
        row < Board.size &&
        col > -piece.cols &&
        col < Board.size;
    if (!near) {
      _ghost = null;
      return;
    }
    final valid = _game.board.canPlace(piece, row, col);
    _ghost = GhostInfo(
      piece,
      row,
      col,
      valid,
      valid ? _game.board.previewClears(piece, row, col) : ClearResult.none,
    );
  }

  // ---- Actions ----------------------------------------------------------

  void _restart() {
    final services = AppServices.of(context);
    services.ads.gameFinished(onDone: () {
      if (!mounted) return;
      _game.removeListener(_onGameChanged);
      _game.dispose();
      setState(() {
        _game = _newGame(DateTime.now());
        _game.addListener(_onGameChanged);
        _recorded = false;
        _newBest = false;
        _totalLines = 0;
        _popup = null;
        _shownEventId = 0;
        _ghost = null;
        _dragIndex = null;
        _bestAtStart = widget.mode == GameMode.daily
            ? services.storage.dailyBest(DateTime.now())
            : services.storage.highScore;
      });
      if (widget.mode == GameMode.classic) {
        services.storage.clearSavedGame();
      }
    });
  }

  void _goHome() {
    final services = AppServices.of(context);
    if (_game.gameOver) {
      services.ads.gameFinished(onDone: () {
        if (mounted) Navigator.of(context).pop();
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  void _watchToRevive() {
    final services = AppServices.of(context);
    final shown = services.ads.showRewarded(onReward: () {
      if (!mounted) return;
      _recorded = false;
      _game.revive();
    });
    if (!shown) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No video is ready right now. Please try again soon.'),
        ),
      );
    }
  }

  void _watchToUndo() {
    final services = AppServices.of(context);
    final shown = services.ads.showRewarded(onReward: () {
      if (mounted) _game.undo();
    });
    if (!shown) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No video is ready right now. Please try again soon.'),
        ),
      );
    }
  }

  // ---- UI ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final services = AppServices.of(context);
    return ListenableBuilder(
      listenable: services.storage,
      builder: (context, _) {
        final theme = AlponaTheme.byId(services.storage.themeId);
        return PopScope(
          canPop: true,
          child: Scaffold(
            body: CustomPaint(
              painter: AlponaBackgroundPainter(theme),
              child: SafeArea(
                child: Stack(
                  key: _stackKey,
                  children: [
                    Column(
                      children: [
                        _topBar(theme),
                        const SizedBox(height: 6),
                        _scoreRow(theme, services),
                        const Spacer(),
                        _boardArea(theme),
                        const Spacer(),
                        _tray(theme),
                        const SizedBox(height: 10),
                        _toolRow(theme),
                        const SizedBox(height: 6),
                        const BannerSlot(),
                      ],
                    ),
                    if (_dragIndex != null) _draggedPiece(theme),
                    if (_game.gameOver) _gameOverPanel(theme),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _topBar(AlponaTheme theme) {
    final daily = widget.mode == GameMode.daily;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: _goHome,
            icon: Icon(Icons.arrow_back_rounded, color: theme.text),
          ),
          Expanded(
            child: Text(
              daily ? 'Daily Challenge' : 'Alpona Blocks',
              style: TextStyle(
                color: theme.text,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scoreRow(AlponaTheme theme, AppServices services) {
    final best = max(_bestAtStart, _game.score);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('SCORE',
                    style: TextStyle(
                        color: theme.textDim,
                        fontSize: 12,
                        letterSpacing: 1.6,
                        fontWeight: FontWeight.w600)),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (child, anim) =>
                      ScaleTransition(scale: anim, child: child),
                  child: Text(
                    '${_game.score}',
                    key: ValueKey<int>(_game.score),
                    style: TextStyle(
                      color: theme.text,
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                children: [
                  Icon(Icons.emoji_events_rounded,
                      size: 16, color: theme.accent),
                  const SizedBox(width: 4),
                  Text('BEST',
                      style: TextStyle(
                          color: theme.textDim,
                          fontSize: 12,
                          letterSpacing: 1.6,
                          fontWeight: FontWeight.w600)),
                ],
              ),
              Text('$best',
                  style: TextStyle(
                      color: theme.text,
                      fontSize: 24,
                      fontWeight: FontWeight.w700)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _boardArea(AlponaTheme theme) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = _side;
        return Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            Container(
              key: _boardKey,
              width: side,
              height: side,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(side / Board.size * 0.35),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: AnimatedBuilder(
                animation: _fx,
                builder: (context, _) => CustomPaint(
                  painter: BoardPainter(
                    board: _game.board,
                    theme: theme,
                    ghost: _ghost,
                    event: _game.lastEvent,
                    effectT: _fx.value,
                  ),
                ),
              ),
            ),
            if (_popup != null)
              Positioned(
                top: side * 0.38,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _fx,
                    builder: (context, _) {
                      final t = _fx.value;
                      return Opacity(
                        opacity: (1.0 - t).clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(0, -40 * t),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: theme.accent.withOpacity(0.92),
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.25),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Text(
                              _popup!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 20,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Board edge length: limited by width, and by height so that short phones
  /// still fit the tray, buttons and banner without overflowing.
  double get _side {
    final size = MediaQuery.of(context).size;
    return min(min(size.width - 32, 440.0), size.height * 0.42);
  }

  double get _boardCell => _side / Board.size;

  Widget _tray(AlponaTheme theme) {
    final slotW = max(_side, 270.0) / 3;
    final trayCell = min(_boardCell * 0.62, slotW / 5.2);
    return SizedBox(
      height: trayCell * 5 + 16,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            SizedBox(
              width: slotW,
              child: _traySlot(i, theme, trayCell),
            ),
        ],
      ),
    );
  }

  Widget _traySlot(int index, AlponaTheme theme, double trayCell) {
    final piece = _game.tray[index];
    final dragging = _dragIndex == index;
    if (piece == null) return const SizedBox.shrink();
    final playable = _game.board.canPlaceAnywhere(piece);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (d) => _dragStart(index, d.globalPosition),
      onPanUpdate: (d) => _dragUpdate(d.globalPosition),
      onPanEnd: (_) => _dragEnd(),
      onPanCancel: _dragEnd,
      child: Center(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: dragging ? 0.25 : 1.0,
          child: CustomPaint(
            size: Size(trayCell * 5, trayCell * 5),
            painter: PiecePainter(piece, theme, trayCell, dim: !playable),
          ),
        ),
      ),
    );
  }

  Widget _draggedPiece(AlponaTheme theme) {
    final piece = _game.tray[_dragIndex!];
    if (piece == null) return const SizedBox.shrink();
    final cell = _boardCell;
    final w = piece.cols * cell;
    final h = piece.rows * cell;
    return Positioned(
      left: _dragPoint.dx - w / 2,
      top: _dragPoint.dy - _lift - h / 2,
      child: IgnorePointer(
        child: Opacity(
          opacity: _ghost == null ? 0.9 : 0.0,
          child: SizedBox(
            width: w,
            height: h,
            child: CustomPaint(painter: PiecePainter(piece, theme, cell)),
          ),
        ),
      ),
    );
  }

  Widget _toolRow(AlponaTheme theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _ToolButton(
          icon: Icons.undo_rounded,
          label: 'Undo (video)',
          enabled: _game.canUndo,
          theme: theme,
          onTap: _watchToUndo,
        ),
        const SizedBox(width: 12),
        _ToolButton(
          icon: Icons.refresh_rounded,
          label: 'Restart',
          enabled: !_game.gameOver,
          theme: theme,
          onTap: () => _confirmRestart(theme),
        ),
      ],
    );
  }

  Future<void> _confirmRestart(AlponaTheme theme) async {
    if (_game.score == 0) {
      _restart();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start a new game?'),
        content: const Text('Your current game will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep playing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('New game'),
          ),
        ],
      ),
    );
    if (ok == true) {
      // Count an abandoned game so the score still counts.
      if (!_recorded) {
        final storage = AppServices.of(context).storage;
        if (widget.mode == GameMode.classic) {
          await storage.recordGame(_game.score, _totalLines);
        }
      }
      _restart();
    }
  }

  Widget _gameOverPanel(AlponaTheme theme) {
    final services = AppServices.of(context);
    final canRevive = !_game.revived && services.ads.rewardedAvailable;
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.55),
        alignment: Alignment.center,
        child: Container(
          width: min(MediaQuery.of(context).size.width - 48, 360),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: theme.boardFill,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: theme.boardLine, width: 2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 84,
                height: 84,
                child: CustomPaint(painter: LogoPainter(theme)),
              ),
              const SizedBox(height: 6),
              Text(
                _newBest ? 'New best!' : 'Game over',
                style: TextStyle(
                  color: theme.text,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${_game.score}',
                style: TextStyle(
                  color: theme.accent,
                  fontSize: 54,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (widget.mode == GameMode.daily)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'Come back tomorrow for a new puzzle',
                    style: TextStyle(color: theme.textDim),
                  ),
                ),
              const SizedBox(height: 16),
              if (canRevive)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _watchToRevive,
                    icon: const Icon(Icons.play_circle_fill_rounded),
                    label: const Text('Watch a video to continue'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              if (canRevive) const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _restart,
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Play again'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: _goHome,
                child: const Text('Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.theme,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final AlponaTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = enabled ? theme.text : theme.textDim.withOpacity(0.5);
    return Material(
      color: theme.boardFill.withOpacity(0.85),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      color: color,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
