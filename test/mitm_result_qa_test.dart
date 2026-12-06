import 'package:flutter_test/flutter_test.dart';
import 'package:wifishield/services/real_mitm_detection_service.dart';

void main() {
  test('Incomplete scan is unknown, not secure', () {
    final result = MitmDetectionResult(
      mitmDetected: false, detectionSucceeded: false,
      detectionType: DetectionType.none, reason: 'Offline',
    );
    expect(result.severityLevel, 'Unknown');
    expect(result.detectionConfidence, 0.0);
    expect(result.userFriendlyDescription, contains('Scan incomplete'));
  });
  test('Completed negative scan does not guarantee safety', () {
    final result = MitmDetectionResult(
      mitmDetected: false, detectionSucceeded: true,
      detectionType: DetectionType.none, reason: 'No indicators',
    );
    expect(result.userFriendlyDescription, contains('No threats detected'));
    expect(result.userFriendlyDescription, isNot(contains('Network Secure')));
  });
}
