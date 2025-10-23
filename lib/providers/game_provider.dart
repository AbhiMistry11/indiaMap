import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class GameProvider extends ChangeNotifier {
  int score = 0;
  int lives = 3;
  int remainingSeconds = 120;
  bool isActive = false;
  String currentQuestion = '';
  List<String> questionPool = [];
  List<String> wrongAnswers = [];
  String? lastTappedId;
  bool? lastTapCorrect;

  Timer? _timer;

  // State ID to full name mapping (matches your SVG)
  final Map<String, String> _stateNames = {
    'IN-AP': 'Andhra Pradesh',
    'IN-BR': 'Bihar',
    'IN-CH': 'Chandigarh',
    'IN-CT': 'Chhattisgarh',
    'IN-GJ': 'Gujarat',
    'IN-HR': 'Haryana',
    'IN-JH': 'Jharkhand',
    'IN-JK': 'Jammu and Kashmir',
    'IN-KA': 'Karnataka',
    'IN-KL': 'Kerala',
    'IN-MH': 'Maharashtra',
    'IN-ML': 'Meghalaya',
    'IN-MN': 'Manipur',
    'IN-MP': 'Madhya Pradesh',
    'IN-MZ': 'Mizoram',
    'IN-NL': 'Nagaland',
    'IN-OR': 'Odisha',
    'IN-PB': 'Punjab',
    'IN-RJ': 'Rajasthan',
    'IN-TG': 'Telangana',
    'IN-TN': 'Tamil Nadu',
    'IN-TR': 'Tripura',
    'IN-UP': 'Uttar Pradesh',
    'IN-UT': 'Uttarakhand',
    'IN-WB': 'West Bengal',
  };

  Future<void> loadDesc() async {
    try {
      final jsonStr = await rootBundle.loadString('assets/desc.json');
      final dynamic data = json.decode(jsonStr);
      final List<String> states = <String>[];

      if (data is List) {
        // If desc.json is an array of {state, info}
        for (final e in data) {
          final String stateName = e['state'] as String;
          final stateId = _mapNameToId(stateName);
          if (stateId != null) {
            states.add(stateId);
          }
        }
      } else if (data is Map) {
        // If desc.json is a map of state names
        for (final key in data.keys) {
          final stateId = _mapNameToId(key.toString());
          if (stateId != null) {
            states.add(stateId);
          }
        }
      }

      // If no states loaded from JSON, use all available states
      if (states.isEmpty) {
        states.addAll(_stateNames.keys);
      }

      questionPool = states;
      questionPool.shuffle();

      debugPrint('Loaded ${questionPool.length} states');
    } catch (e) {
      debugPrint('Error loading desc.json: $e');
      // Fallback: use all states
      questionPool = _stateNames.keys.toList();
      questionPool.shuffle();
    }
    notifyListeners();
  }

  void start() {
    if (questionPool.isEmpty) {
      debugPrint('Question pool is empty, cannot start game');
      return;
    }

    isActive = true;
    score = 0;
    lives = 3;
    remainingSeconds = 120;
    wrongAnswers = [];
    lastTappedId = null;
    lastTapCorrect = null;

    _nextQuestion();

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      remainingSeconds--;
      if (remainingSeconds <= 0 || lives <= 0 || questionPool.isEmpty) {
        end();
      } else {
        notifyListeners();
      }
    });

    notifyListeners();
  }

  void end() {
    _timer?.cancel();
    isActive = false;
    notifyListeners();
  }

  void _nextQuestion() {
    if (questionPool.isEmpty) {
      end();
      return;
    }
    currentQuestion = questionPool.removeLast();
    // Clear last tap feedback after a short delay
    Future.delayed(const Duration(milliseconds: 100), () {
      lastTappedId = null;
      lastTapCorrect = null;
      notifyListeners();
    });
    notifyListeners();
  }

  void onTapState(String stateId) {
    if (!isActive) return;

    lastTappedId = stateId;

    if (stateId == currentQuestion) {
      // Correct answer
      score += 10;
      lastTapCorrect = true;
      notifyListeners();

      // Show feedback briefly before next question
      Future.delayed(const Duration(milliseconds: 500), () {
        if (isActive) {
          _nextQuestion();
        }
      });
    } else {
      // Wrong answer
      lives -= 1;
      wrongAnswers.add(currentQuestion);
      lastTapCorrect = false;
      notifyListeners();

      if (lives <= 0) {
        end();
      } else {
        // Show feedback briefly before next question
        Future.delayed(const Duration(milliseconds: 800), () {
          if (isActive) {
            _nextQuestion();
          }
        });
      }
    }
  }

  String toDisplayName(String stateId) {
    return _stateNames[stateId] ?? stateId;
  }

  String? _mapNameToId(String name) {
    // Try to find matching state by name
    final normalized = name.trim().toLowerCase();

    for (final entry in _stateNames.entries) {
      if (entry.value.toLowerCase() == normalized) {
        return entry.key;
      }
    }

    // If not found, try to construct ID from name
    // e.g., "Maharashtra" -> "IN-MH" (if it exists in our map)
    final constructed = 'IN-${name.trim().replaceAll(' ', '-').toUpperCase()}';
    if (_stateNames.containsKey(constructed)) {
      return constructed;
    }

    // Try matching with abbreviations
    final abbrev = name.replaceAll(RegExp(r'[a-z\s]'), '');
    final withAbbrev = 'IN-$abbrev';
    if (_stateNames.containsKey(withAbbrev)) {
      return withAbbrev;
    }

    debugPrint('Could not map state name: $name');
    return null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}