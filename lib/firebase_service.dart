import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class FirebaseService {
  bool _initialized = false;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _db = FirebaseDatabase.instance.ref();

  Future<void> ensureInitialized() async {
    if (_initialized) return;
    await Firebase.initializeApp();
    _initialized = true;
  }

  User? get currentUser => _auth.currentUser;

  Future<User?> signInAnon() async {
    if (_auth.currentUser != null) return _auth.currentUser;
    final cred = await _auth.signInAnonymously();
    return cred.user;
  }

  Future<void> saveProfile({required String uid, required Map<String, dynamic> profile}) async {
    await _db.child('profiles').child(uid).set(profile);
  }

  Future<void> saveScore({
    required String uid,
    required String name,
    required int score,
    required int timeSec,
  }) async {
    final ref = _db.child('leaderboard').push();
    await ref.set({
      'uid': uid,
      'name': name,
      'score': score,
      'timeSec': timeSec,
      'createdAt': ServerValue.timestamp,
    });
  }

  Query leaderboardQuery({int limit = 20}) {
    return _db.child('leaderboard').orderByChild('score').limitToLast(limit);
  }
}
