import 'package:civicpulse_flutter/data/models/citizen_profile.dart';
import 'package:civicpulse_flutter/data/models/pothole_report.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CivicScoreRules', () {
    test('guests receive zero points regardless of extras', () {
      final award = CivicScoreRules.calculateAward(
        isGuest: true,
        extraAngleCount: 3,
        hasDescription: true,
      );
      expect(award.isGuest, isTrue);
      expect(award.totalPoints, 0);
    });

    test('signed-in users earn base + extra angles + description capped at 25', () {
      final basic = CivicScoreRules.calculateAward(
        isGuest: false,
        extraAngleCount: 0,
        hasDescription: false,
      );
      expect(basic.totalPoints, 10);

      final detailed = CivicScoreRules.calculateAward(
        isGuest: false,
        extraAngleCount: 3,
        hasDescription: true,
      );
      expect(detailed.basePoints, 10);
      expect(detailed.angleBonus, 9);
      expect(detailed.descriptionBonus, 3);
      expect(detailed.totalPoints, 22);
      expect(detailed.totalPoints, lessThanOrEqualTo(25));

      final clamped = CivicScoreRules.calculateAward(
        isGuest: false,
        extraAngleCount: 99,
        hasDescription: true,
      );
      expect(clamped.totalPoints, 22);
    });
  });

  group('CivicTier', () {
    test('maps scores to expected progression tiers', () {
      expect(CivicTier.forScore(0).name, 'Road Watcher');
      expect(CivicTier.forScore(30).name, 'Street Guardian');
      expect(CivicTier.forScore(100).name, 'City Champion');
      expect(CivicTier.forScore(250).name, 'Civic Hero');
      expect(CivicTier.forScore(250).nextScore, isNull);
    });
  });

  group('CitizenUserProfile', () {
    test('produces exact 10-field Firestore create payload', () {
      const profile = CitizenUserProfile(
        uid: 'user-123',
        displayName: 'Farhan C',
        email: 'farhan@example.com',
        authProvider: 'google',
        civicScore: 16,
        reportsCount: 1,
        extraAnglesCount: 1,
        descriptionsCount: 1,
      );
      final map = profile.toCreateFirestoreMap();
      expect(map.keys, <String>[
        'uid',
        'displayName',
        'email',
        'authProvider',
        'civicScore',
        'reportsCount',
        'extraAnglesCount',
        'descriptionsCount',
        'createdAt',
        'updatedAt',
      ]);
      expect(map['uid'], 'user-123');
      expect(map['authProvider'], 'google');
      expect(map['civicScore'], 16);
    });
  });

  group('PotholeReport integration parsing', () {
    test('parses description, extra angles, reporter metadata, and CivicScore', () {
      final report = PotholeReport.fromJson(<String, dynamic>{
        'report_id': 'rep-1',
        'latitude': 10.01,
        'longitude': 76.34,
        'gps_accuracy': 4.2,
        'captured_at': '2026-12-22T10:00:00Z',
        'uploaded_at': '2026-12-22T10:00:05Z',
        'detection_confidence': 0.91,
        'detection_model': 'yolov8n-tflite',
        'device_report_id': 'dev-1',
        'status': 'Submitted',
        'created_at': '2026-12-22T10:00:05Z',
        'updated_at': '2026-12-22T10:00:05Z',
        'image_url': '/api/reports/rep-1/image',
        'description': 'Deep pothole near school',
        'extra_images': <Map<String, dynamic>>[
          {'label': 'Close-up', 'image_url': '/api/reports/rep-1/extra-images/0'},
        ],
        'reporter_name': 'Farhan C',
        'reporter_email': 'farhan@example.com',
        'reporter_provider': 'google',
        'reporter_is_guest': false,
        'civic_score_awarded': 16,
      });

      expect(report.description, 'Deep pothole near school');
      expect(report.extraImages.length, 1);
      expect(report.extraImages.first.label, 'Close-up');
      expect(report.reporterName, 'Farhan C');
      expect(report.reporterIsGuest, isFalse);
      expect(report.civicScoreAwarded, 16);
    });
  });
}
