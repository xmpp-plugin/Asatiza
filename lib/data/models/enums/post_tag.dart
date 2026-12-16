import '../../../l10n/app_localizations.dart';

/// The one tag every post carries (plan section 4): a preset, or [custom]
/// with the text in `Post.customTag` (PHASE_015).
enum PostTag {
  reminder,
  tajweedTip,
  hifz,
  question,
  classAnnouncement,
  achievement,
  nazra,
  nooraniQaida,
  tafsir,
  hadith,
  arabic,
  dua,
  teachingTip,
  studyResource,

  /// The author's own tag text (`Post.customTag`).
  custom;

  /// The tags offered as chips on Create post (all but [custom]).
  static List<PostTag> get presets =>
      values.where((t) => t != PostTag.custom).toList();

  /// Achievement and class announcement tags use the gold tint.
  bool get isGold =>
      this == PostTag.achievement || this == PostTag.classAnnouncement;
}

extension PostTagLabel on PostTag {
  /// The preset's name; [PostTag.custom] shows "Custom" (the post's own
  /// text is shown instead where it is known).
  String label(AppLocalizations l10n) => switch (this) {
    PostTag.reminder => l10n.tagReminder,
    PostTag.tajweedTip => l10n.tagTajweedTip,
    PostTag.hifz => l10n.tagHifz,
    PostTag.question => l10n.tagQuestion,
    PostTag.classAnnouncement => l10n.tagClassAnnouncement,
    PostTag.achievement => l10n.tagAchievement,
    PostTag.nazra => l10n.tagNazra,
    PostTag.nooraniQaida => l10n.tagNooraniQaida,
    PostTag.tafsir => l10n.tagTafsir,
    PostTag.hadith => l10n.tagHadith,
    PostTag.arabic => l10n.tagArabic,
    PostTag.dua => l10n.tagDua,
    PostTag.teachingTip => l10n.tagTeachingTip,
    PostTag.studyResource => l10n.tagStudyResource,
    PostTag.custom => l10n.tagCustom,
  };
}
