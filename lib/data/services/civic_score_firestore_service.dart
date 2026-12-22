import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../models/citizen_profile.dart';

class CivicScoreFirestoreService {
  CivicScoreFirestoreService({FirebaseFirestore? firestoreOverride})
      : _firestore = firestoreOverride;

  final FirebaseFirestore? _firestore;

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  CollectionReference<Map<String, dynamic>> get _citizenReports =>
      _db.collection('citizen_reports');

  /// Ensures `users/{uid}` exists for signed-in (non-anonymous) users.
  Future<void> ensureUserProfile(AuthUserSession session) async {
    if (session.isGuest) return;
    final ref = _users.doc(session.uid);
    final snap = await ref.get();
    if (!snap.exists) {
      final profile = CitizenUserProfile(
        uid: session.uid,
        displayName: session.displayName,
        email: session.email,
        authProvider: session.authProvider,
        civicScore: 0,
        reportsCount: 0,
        extraAnglesCount: 0,
        descriptionsCount: 0,
      );
      await ref.set(profile.toCreateFirestoreMap());
    }
  }

  /// Live profile stream for signed-in citizens; returns `null` for guests.
  Stream<CitizenUserProfile?> watchUserProfile(AuthUserSession? session) {
    if (session == null || session.isGuest) {
      return Stream<CitizenUserProfile?>.value(null);
    }
    return _users.doc(session.uid).snapshots().map((snap) {
      if (!snap.exists) {
        return CitizenUserProfile(
          uid: session.uid,
          displayName: session.displayName,
          email: session.email,
          authProvider: session.authProvider,
          civicScore: 0,
          reportsCount: 0,
          extraAnglesCount: 0,
          descriptionsCount: 0,
        );
      }
      return CitizenUserProfile.fromFirestore(snap);
    });
  }

  /// Saves optional description + extra angle thumbnails to `citizen_reports/{reportId}`
  /// and atomically awards CivicScore points to `users/{uid}` (signed-in users only).
  Future<CivicScoreAward> recordReportEnhancementsAndScore({
    required AuthUserSession session,
    required String reportId,
    required double latitude,
    required double longitude,
    required double gpsAccuracy,
    required double detectionConfidence,
    required String description,
    required List<ExtraAnglePhoto> extraAngles,
  }) async {
    final trimmedDesc = description.trim();
    final safeDesc = trimmedDesc.length > 500
        ? trimmedDesc.substring(0, 500)
        : trimmedDesc;
    final boundedAngles = extraAngles.take(CivicScoreRules.maxExtraAngles).toList();

    final encodedAngles = <Map<String, dynamic>>[];
    for (final angle in boundedAngles) {
      final encoded = await _encodeThumbnailBase64(angle);
      if (encoded != null && encoded.isNotEmpty) {
        encodedAngles.add(angle.toFirestoreMap(encoded));
      }
    }

    final award = CivicScoreRules.calculateAward(
      isGuest: session.isGuest,
      extraAngleCount: encodedAngles.length,
      hasDescription: safeDesc.isNotEmpty,
    );

    final safeAuthorName = session.displayName.trim().isEmpty
        ? (session.isGuest ? 'Guest Citizen' : 'Citizen')
        : (session.displayName.trim().length > 100
            ? session.displayName.trim().substring(0, 100)
            : session.displayName.trim());

    final reportRef = _citizenReports.doc(reportId);
    final reportPayload = <String, dynamic>{
      'reportId': reportId,
      'userId': session.uid,
      'isGuest': session.isGuest,
      'authorName': safeAuthorName,
      'latitude': latitude,
      'longitude': longitude,
      'gpsAccuracy': gpsAccuracy,
      'detectionConfidence': detectionConfidence,
      'description': safeDesc,
      'anglePhotos': encodedAngles,
      'pointsAwarded': award.totalPoints,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (session.isGuest) {
      await reportRef.set(reportPayload);
      return award;
    }

    final userRef = _users.doc(session.uid);
    final hasDescriptionInt = safeDesc.isNotEmpty ? 1 : 0;

    await _db.runTransaction((tx) async {
      final existingReport = await tx.get(reportRef);
      if (existingReport.exists) {
        // Already scored for this report_id; do not double-count.
        return;
      }

      final userSnap = await tx.get(userRef);
      tx.set(reportRef, reportPayload);

      if (!userSnap.exists) {
        final newProfile = CitizenUserProfile(
          uid: session.uid,
          displayName: safeAuthorName,
          email: session.email,
          authProvider: session.authProvider,
          civicScore: award.totalPoints,
          reportsCount: 1,
          extraAnglesCount: encodedAngles.length,
          descriptionsCount: hasDescriptionInt,
        );
        tx.set(userRef, newProfile.toCreateFirestoreMap());
      } else {
        final prev = CitizenUserProfile.fromFirestore(userSnap);
        final safeEmail = session.email.trim();
        tx.update(userRef, <String, dynamic>{
          'displayName': safeAuthorName,
          'email': safeEmail.length > 254
              ? safeEmail.substring(0, 254)
              : safeEmail,
          'civicScore': prev.civicScore + award.totalPoints,
          'reportsCount': prev.reportsCount + 1,
          'extraAnglesCount': prev.extraAnglesCount + encodedAngles.length,
          'descriptionsCount': prev.descriptionsCount + hasDescriptionInt,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });

    return award;
  }

  Future<String?> _encodeThumbnailBase64(ExtraAnglePhoto angle) async {
    if (angle.base64Jpeg != null && angle.base64Jpeg!.isNotEmpty) {
      return angle.base64Jpeg;
    }
    try {
      final bytes = await File(angle.localPath).readAsBytes();
      return await Isolate.run(() {
        final decoded = img.decodeImage(bytes);
        if (decoded == null) return null;
        final resized = img.copyResize(
          decoded,
          width: decoded.width >= decoded.height ? 640 : null,
          height: decoded.height > decoded.width ? 640 : null,
        );
        final jpg = img.encodeJpg(resized, quality: 58);
        return base64Encode(jpg);
      });
    } catch (e) {
      debugPrint('Failed to compress extra angle image: $e');
      return null;
    }
  }
}
