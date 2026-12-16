import 'certificate_status.dart';

/// Which certificate card a teacher sees (PHASE_014). Display only: the app
/// never writes `is_verified`.
class CertificateStatusRules {
  const CertificateStatusRules();

  /// Verified always wins (with or without a stored file); otherwise a
  /// stored certificate means it is in review.
  CertificateStatus statusOf({
    required bool isVerified,
    required int certificateCount,
  }) {
    if (isVerified) {
      return CertificateStatus.approved;
    }
    return certificateCount > 0
        ? CertificateStatus.inReview
        : CertificateStatus.none;
  }
}
