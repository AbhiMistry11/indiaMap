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
  String _username = 'Player'; // Default value
  bool _dialogShown = false;

  @override
  void initState() {
    super.initState();
    final gp = context.read<GameProvider>();
    gp.loadDesc();
    _loadUsername();
  }

  Future<void> _loadUsername() async {
    // Try to get username from current user's profile
    final user = _service.currentUser;
    if (user != null && _username == 'Player') {
      final name = await _service.getUserName(user.uid);
      if (name != null && mounted) {
        setState(() {
          _username = name;
        });
        debugPrint('Loaded username from profile: $name');
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Get username from route arguments (this takes priority)
    final args = ModalRoute.of(context)?.settings.arguments as Map?;
    if (args != null && args['name'] != null) {
      final name = args['name'] as String;
      debugPrint('Route arguments: $args');
      debugPrint('Username from route: $name');
      if (_username != name) {
        setState(() {
          _username = name;
        });
      }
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
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.person, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      _username,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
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
    final elapsed = 120 - gp.remainingSeconds;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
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
              Text('Player: $_username'), // Show username in dialog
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
                // Ensure user is authenticated
                var user = _service.currentUser;
                if (user == null) {
                  debugPrint('No user found, signing in anonymously...');
                  user = await _service.signInAnon();
                }

                final uid = user?.uid ?? 'unknown';
                final playerName = _username ?? 'Player';

                debugPrint('=== SAVING SCORE ===');
                debugPrint('UID: $uid');
                debugPrint('Name: $playerName');
                debugPrint('Score: ${gp.score}');
                debugPrint('Time: $elapsed');

                // Show loading indicator
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                        SizedBox(width: 16),
                        Text('Saving score...'),
                      ],
                    ),
                    duration: Duration(seconds: 2),
                  ),
                );

                try {
                  await _service.saveScore(
                    uid: uid,
                    name: playerName,
                    score: gp.score,
                    timeSec: elapsed,
                  );

                  debugPrint('Score saved successfully!');

                  if (!mounted) return;
                  Navigator.of(context).pop();

                  ScaffoldMessenger.of(context).clearSnackBars();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Score saved for $playerName!'),
                      backgroundColor: Colors.green,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                } catch (e, stackTrace) {
                  debugPrint('Error saving score: $e');
                  debugPrint('Stack trace: $stackTrace');

                  if (!mounted) return;

                  ScaffoldMessenger.of(context).clearSnackBars();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error saving score: $e'),
                      backgroundColor: Colors.red,
                      duration: const Duration(seconds: 3),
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