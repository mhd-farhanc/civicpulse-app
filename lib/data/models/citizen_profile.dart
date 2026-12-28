import 'package:cloud_firestore/cloud_firestore.dart';

/// CivicScore reward tier for signed-in citizens.
class CivicTier {
  const CivicTier({
    required this.name,
    required this.description,
    required this.minScore,
    required this.nextScore,
  });

  final String name;
  final String description;
  final int minScore;
  final int? nextScore;

  double progressFor(int score) {
    final target = nextScore;
    if (target == null || target <= minScore) return 1.0;
    final raw = (score - minScore) / (target - minScore);
    if (raw < 0) return 0.0;
    if (raw > 1) return 1.0;
    return raw;
  }

  static CivicTier forScore(int score) {
    if (score >= 250) {
      return const CivicTier(
        name: 'Civic Hero',
        description: 'Top neighborhood road protector',
        minScore: 250,
        nextScore: null,
      );
    }
    if (score >= 100) {
      return const CivicTier(
        name: 'City Champion',
        description: 'Helping crews fix streets faster',
        minScore: 100,
        nextScore: 250,
      );
    }
    if (score >= 30) {
      return const CivicTier(
        name: 'Street Guardian',
        description: 'Trusted community road spotter',
        minScore: 30,
        nextScore: 100,
      );
    }
    return const CivicTier(
      name: 'Road Watcher',
      description: 'Getting started — rewards coming soon',
      minScore: 0,
      nextScore: 30,
    );
  }
}

/// Points calculation rules kept strictly within Firestore Security Rules bounds (0..25/report).
class CivicScoreRules {
  const CivicScoreRules._();

  static const int baseReportPoints = 10;
  static const int pointsPerExtraAngle = 3;
  static const int maxExtraAngles = 3;
  static const int descriptionBonusPoints = 3;
  static const int maxPointsPerReport = 25;

  static CivicScoreAward calculateAward({
    required bool isGuest,
    required int extraAngleCount,
    required bool hasDescription,
  }) {
    if (isGuest) {
      return const CivicScoreAward(
        basePoints: 0,
        angleBonus: 0,
        descriptionBonus: 0,
        totalPoints: 0,
        isGuest: true,
      );
    }
    final clampedAngles = extraAngleCount.clamp(0, maxExtraAngles);
    final angleBonus = clampedAngles * pointsPerExtraAngle;
    final descriptionBonus = hasDescription ? descriptionBonusPoints : 0;
    final total = (baseReportPoints + angleBonus + descriptionBonus)
        .clamp(0, maxPointsPerReport);
    return CivicScoreAward(
      basePoints: baseReportPoints,
      angleBonus: angleBonus,
      descriptionBonus: descriptionBonus,
      totalPoints: total,
      isGuest: false,
    );
  }
}

class CivicScoreAward {
  const CivicScoreAward({
    required this.basePoints,
    required this.angleBonus,
    required this.descriptionBonus,
    required this.totalPoints,
    required this.isGuest,
  });

  final int basePoints;
  final int angleBonus;
  final int descriptionBonus;
  final int totalPoints;
  final bool isGuest;
}

/// Optional additional angle photo attached to a confirmed pothole report.
class ExtraAnglePhoto {
  const ExtraAnglePhoto({
    required this.label,
    required this.localPath,
    required this.capturedAtUtc,
    this.base64Jpeg,
  });

  final String label;
  final String localPath;
  final DateTime capturedAtUtc;
  final String? base64Jpeg;

  Map<String, dynamic> toFirestoreMap(String encodedJpeg) {
    return <String, dynamic>{
      'label': label,
      'imageBase64': encodedJpeg,
      'capturedAt': capturedAtUtc.toUtc().toIso8601String(),
    };
  }
}

/// Signed-in user session summary exposed by [FirebaseAuthService], Field Worker, or Authority login.
class AuthUserSession {
  const AuthUserSession({
    required this.uid,
    required this.isGuest,
    required this.authProvider,
    required this.displayName,
    required this.email,
    this.isAuthorityAdmin = false,
    this.isFieldWorker = false,
  });

  final String uid;
  final bool isGuest;
  final String authProvider; // 'google', 'password', 'anonymous', 'worker', or 'authority'
  final String displayName;
  final String email;
  final bool isAuthorityAdmin;
  final bool isFieldWorker;

  String get firstLabel {
    final trimmed = displayName.trim();
    if (trimmed.isNotEmpty) {
      return trimmed.split(RegExp(r'\s+')).first;
    }
    if (email.contains('@')) {
      return email.split('@').first;
    }
    return isGuest ? 'Guest' : 'Citizen';
  }
}

/// Firestore citizen profile stored in `users/{uid}` (non-anonymous users).
class CitizenUserProfile {
  const CitizenUserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.authProvider,
    required this.civicScore,
    required this.reportsCount,
    required this.extraAnglesCount,
    required this.descriptionsCount,
    this.createdAt,
    this.updatedAt,
  });

  final String uid;
  final String displayName;
  final String email;
  final String authProvider; // 'google' or 'password'
  final int civicScore;
  final int reportsCount;
  final int extraAnglesCount;
  final int descriptionsCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  CivicTier get tier => CivicTier.forScore(civicScore);

  CitizenUserProfile copyWith({
    String? displayName,
    String? email,
    int? civicScore,
    int? reportsCount,
    int? extraAnglesCount,
    int? descriptionsCount,
    DateTime? updatedAt,
  }) {
    return CitizenUserProfile(
      uid: uid,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      authProvider: authProvider,
      civicScore: civicScore ?? this.civicScore,
      reportsCount: reportsCount ?? this.reportsCount,
      extraAnglesCount: extraAnglesCount ?? this.extraAnglesCount,
      descriptionsCount: descriptionsCount ?? this.descriptionsCount,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory CitizenUserProfile.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return CitizenUserProfile.fromMap(doc.id, data);
  }

  factory CitizenUserProfile.fromMap(String uid, Map<String, dynamic> data) {
    DateTime? parseTime(dynamic value) {
      if (value is Timestamp) return value.toDate().toUtc();
      if (value is DateTime) return value.toUtc();
      if (value is String) return DateTime.tryParse(value)?.toUtc();
      return null;
    }

    int parseInt(dynamic value) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      return 0;
    }

    return CitizenUserProfile(
      uid: (data['uid'] as String?) ?? uid,
      displayName: (data['displayName'] as String?) ?? 'Citizen',
      email: (data['email'] as String?) ?? '',
      authProvider: (data['authProvider'] as String?) ?? 'password',
      civicScore: parseInt(data['civicScore']),
      reportsCount: parseInt(data['reportsCount']),
      extraAnglesCount: parseInt(data['extraAnglesCount']),
      descriptionsCount: parseInt(data['descriptionsCount']),
      createdAt: parseTime(data['createdAt']),
      updatedAt: parseTime(data['updatedAt']),
    );
  }

  /// Exact 10-field schema validated by `firestore.rules`.
  Map<String, dynamic> toCreateFirestoreMap() {
    final safeName = displayName.trim().isEmpty
        ? 'Citizen'
        : displayName.trim().substring(
            0,
            displayName.trim().length > 100 ? 100 : displayName.trim().length,
          );
    final safeEmail = email.trim().substring(
      0,
      email.trim().length > 254 ? 254 : email.trim().length,
    );
    return <String, dynamic>{
      'uid': uid,
      'displayName': safeName,
      'email': safeEmail,
      'authProvider': authProvider == 'google' ? 'google' : 'password',
      'civicScore': civicScore,
      'reportsCount': reportsCount,
      'extraAnglesCount': extraAnglesCount,
      'descriptionsCount': descriptionsCount,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
