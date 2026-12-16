/// The teacher's certificate state shown in the menu drawer (PHASE_014,
/// artboard 25c).
enum CertificateStatus {
  /// No certificate uploaded and not verified: invite to upload.
  none,

  /// Uploaded, waiting for the review team.
  inReview,

  /// Verified teacher.
  approved,
}
