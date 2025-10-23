class UserScore {
  final String id;
  final String uid;
  final String name;
  final int score;
  final int timeSec;
  final int? createdAt;

  UserScore({
    required this.id,
    required this.uid,
    required this.name,
    required this.score,
    required this.timeSec,
    this.createdAt,
  });

  factory UserScore.fromMap(String id, Map<dynamic, dynamic> map) {
    return UserScore(
      id: id,
      uid: map['uid']?.toString() ?? '',
      name: map['name']?.toString() ?? 'Unknown',
      score: map['score'] as int? ?? 0,
      timeSec: map['timeSec'] as int? ?? 0,
      createdAt: map['createdAt'] as int?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'score': score,
      'timeSec': timeSec,
      'createdAt': createdAt,
    };
  }
}