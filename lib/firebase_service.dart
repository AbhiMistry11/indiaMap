import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

class FirebaseService {
  bool _initialized = false;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _db = FirebaseDatabase.instance.ref();

  Future<void> ensureInitialized() async {
    if (_initialized) {
      debugPrint('Firebase already initialized');
      return;
    }
    debugPrint('Initializing Firebase...');
    await Firebase.initializeApp();
    _initialized = true;
    debugPrint('Firebase initialized successfully');
  }

  User? get currentUser {
    final user = _auth.currentUser;
    debugPrint('Current user: ${user?.uid ?? "null"}');
    return user;
  }

  Future<User?> signInAnon() async {
    debugPrint('Attempting anonymous sign in...');
    if (_auth.currentUser != null) {
      debugPrint('User already signed in: ${_auth.currentUser!.uid}');
      return _auth.currentUser;
    }
    final cred = await _auth.signInAnonymously();
    debugPrint('Anonymous sign in successful: ${cred.user?.uid}');
    return cred.user;
  }

  Future<void> saveProfile({
    required String uid,
    required Map<String, dynamic> profile,
  }) async {
    debugPrint('Saving profile for uid: $uid');
    debugPrint('Profile data: $profile');
    await _db.child('profiles').child(uid).set(profile);
    debugPrint('Profile saved successfully');
  }

  Future<String?> getUserName(String uid) async {
    try {
      debugPrint('Fetching username for uid: $uid');
      final snapshot = await _db.child('profiles').child(uid).child('name').get();
      if (snapshot.exists) {
        final name = snapshot.value as String?;
        debugPrint('Found username: $name');
        return name;
      }
      debugPrint('No username found in profile');
      return null;
    } catch (e) {
      debugPrint('Error fetching username: $e');
      return null;
    }
  }

  Future<void> saveScore({
    required String uid,
    required String name,
    required int score,
    required int timeSec,
  }) async {
    debugPrint('========== SAVE SCORE START ==========');
    debugPrint('UID: $uid');
    debugPrint('Name: "$name" (length: ${name.length})');
    debugPrint('Score: $score');
    debugPrint('Time: ${timeSec}s');

    // Validate inputs
    if (name.isEmpty) {
      debugPrint('WARNING: Name is empty!');
    }

    final ref = _db.child('leaderboard').push();
    debugPrint('Generated ref path: ${ref.path}');

    final data = {
      'uid': uid,
      'name': name,
      'score': score,
      'timeSec': timeSec,
      'createdAt': ServerValue.timestamp,
    };

    debugPrint('Data to save: $data');

    try {
      await ref.set(data);
      debugPrint('Score saved successfully to Firebase!');
      debugPrint('========== SAVE SCORE END ==========');
    } catch (e, stackTrace) {
      debugPrint('ERROR saving score: $e');
      debugPrint('Stack trace: $stackTrace');
      debugPrint('========== SAVE SCORE FAILED ==========');
      rethrow;
    }
  }

  Query leaderboardQuery({int limit = 20}) {
    debugPrint('Creating leaderboard query with limit: $limit');
    return _db.child('leaderboard').orderByChild('score').limitToLast(limit);
  }

  // Helper method to test if Firebase connection is working
  Future<bool> testConnection() async {
    try {
      debugPrint('Testing Firebase connection...');
      await _db.child('.info/connected').get();
      debugPrint('Firebase connection successful');
      return true;
    } catch (e) {
      debugPrint('Firebase connection failed: $e');
      return false;
    }
  }

  // Helper method to read all leaderboard entries (for debugging)
  Future<void> debugPrintLeaderboard() async {
    try {
      debugPrint('========== CURRENT LEADERBOARD ==========');
      final snapshot = await _db.child('leaderboard').get();
      if (snapshot.exists) {
        final data = snapshot.value as Map<dynamic, dynamic>;
        data.forEach((key, value) {
          debugPrint('Entry $key: $value');
        });
      } else {
        debugPrint('Leaderboard is empty');
      }
      debugPrint('========== END LEADERBOARD ==========');
    } catch (e) {
      debugPrint('Error reading leaderboard: $e');
    }
  }
}