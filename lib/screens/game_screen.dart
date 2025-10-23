import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/game_provider.dart';
import '../widgets/map_widget.dart';
import '/firebase_service.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final FirebaseService _service = FirebaseService();
  bool _wasActive = false;
  String? _username;
  bool _dialogShown = false;

  @override
  void initState() {
    super.initState();
    final gp = context.read<GameProvider>();
    gp.loadDesc();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Get username from route arguments
    if (_username == null) {
      final args = ModalRoute.of(context)?.settings.arguments as Map?;
      _username = args?['name'] ?? 'Player';
    }
  }

  @override
  Widget build(BuildContext context) {
    final gp = context.watch<GameProvider>();

    // Show game over dialog when game ends
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_wasActive && !gp.isActive && !_dialogShown) {
        _dialogShown = true;
        _showGameOverDialog(gp);
      }
      if (gp.isActive) {
        _dialogShown = false;
      }
      _wasActive = gp.isActive;
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('State Track: India'),
        actions: [
          IconButton(
            icon: const Icon(Icons.emoji_events),
            onPressed: () => Navigator.pushNamed(context, '/leaderboard'),
          ),
          if (_username != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Text(
                  _username!,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (gp.isActive) _StatsBar(gp: gp),
          Expanded(
            child: MapWidget(
              onStateTap: gp.onTapState,
              highlightedState: gp.lastTappedId,
              isCorrect: gp.lastTapCorrect,
            ),
          ),
          if (!gp.isActive)
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: gp.questionPool.isEmpty ? gp.loadDesc : gp.start,
                child: Text(gp.questionPool.isEmpty ? 'Load Game' : 'Start Game'),
              ),
            ),
          if (gp.isActive)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              color: Colors.blue.withOpacity(0.1),
              child: Text(
                'Find: ${gp.toDisplayName(gp.currentQuestion)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }

  void _showGameOverDialog(GameProvider gp) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final elapsed = 120 - gp.remainingSeconds;
        return AlertDialog(
          title: const Text('Game Over!'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Final Score: ${gp.score}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text('Time: ${elapsed}s'),
              Text('Lives Lost: ${3 - gp.lives}'),
              if (gp.wrongAnswers.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text(
                  'States you missed:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 120,
                  child: ListView.builder(
                    itemCount: gp.wrongAnswers.length,
                    itemBuilder: (context, index) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text('• ${gp.toDisplayName(gp.wrongAnswers[index])}'),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                gp.start();
              },
              child: const Text('Play Again'),
            ),
            FilledButton.icon(
              onPressed: () async {
                final uid = _service.currentUser?.uid ?? 'unknown';
                try {
                  await _service.saveScore(
                    uid: uid,
                    name: _username ?? 'Player',
                    score: gp.score,
                    timeSec: elapsed,
                  );
                  if (!mounted) return;
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Score saved to Leaderboard!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error saving score: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.save),
              label: const Text('Save Score'),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    super.dispose();
  }
}

class _StatsBar extends StatelessWidget {
  final GameProvider gp;
  const _StatsBar({required this.gp});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      color: Colors.grey.shade100,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _item('Score', gp.score.toString(), Colors.blue),
          _item('Lives', '❤️ ' * gp.lives, Colors.red),
          _item(
            'Time',
            '${gp.remainingSeconds ~/ 60}:${(gp.remainingSeconds % 60).toString().padLeft(2, '0')}',
            gp.remainingSeconds <= 30 ? Colors.red : Colors.green,
          ),
        ],
      ),
    );
  }

  Widget _item(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
            fontSize: 16,
          ),
        ),
      ],
    );
  }
}