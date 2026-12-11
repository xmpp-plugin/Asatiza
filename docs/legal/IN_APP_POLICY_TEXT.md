# In-App Policy Text — Proposed Update (DRAFT)

Proposed new English values for the strings shown in **Settings → Content policy / Privacy policy / Terms of use** (`lib/features/settings/presentation/policy_screen.dart`) and on the sign-up consent line.

- Only the **values** of existing keys in `lib/l10n/app_en.arb` change. No keys are added or removed and no screen code changes; `app_localizations_en.dart` is regenerated with `flutter gen-l10n`.
- Each point checked against the code on 2026-12-11 (VERIFIED) unless marked otherwise.
- Replace `[support email]` and `[privacy policy URL]` before applying.

## Why the current text must change

| Key | Problem |
|---|---|
| `consentSuffix`, `termsJoinBody` | "Parents may sign up for their child" contradicts the 18+ age gate, the owner decision (no child accounts) and the 18+ target audience in Play Console. |
| `privacyCollectBody` | Says "crash reports", but Crashlytics is not in the app. |
| `privacyChoicesBody` | Mentions "our website" with no address or contact. |
| `contentNotAllowed4` | Does not mention sexual or violent content, threats or impersonation (Play's user-generated content policy). |
| `contentReportingBody` | Leaves out reviews, chat reporting and blocking. |
| `privacy*` | No service providers, no security statement, no contact, no link to the full policy. |

---

## Sign-up

| Key | New value |
|---|---|
| `consentSuffix` | `.` |

The line then reads: "I am 18 or older and agree to the Terms and Privacy Policy."

## Content policy

| Key | New value |
|---|---|
| `contentAimTitle` | Our purpose |
| `contentAimBody` | Asatiza is a professional community for Quran teachers and students. Everything you share here, including your profile, posts, comments, messages and reviews, should be respectful, truthful and beneficial to others. |
| `contentShareTitle` | What you can share |
| `contentShare1` | Quranic verses, hadith and Islamic reminders, with their source |
| `contentShare2` | Tajweed and Hifz tips, questions and study routines |
| `contentShare3` | Class announcements and student achievements, shared with the student's permission |
| `contentNotAllowedTitle` | What is not allowed |
| `contentNotAllowed1` | Music, songs or music videos |
| `contentNotAllowed2` | Political content, sectarian debate, or attacks on any group or scholar |
| `contentNotAllowed3` | Spam, advertising or paid promotion outside your own profile |
| `contentNotAllowed4` | Hate, harassment, threats, sexual or violent content, impersonation, or sharing anyone's private details |
| `contentReportingTitle` | Reporting and enforcement |
| `contentReportingBody` | Tap Report on any post, comment, review or profile, including from a chat, and use Block to stop someone from contacting you. A post reported by three different members is hidden automatically until our team reviews it. We review every report and may remove content, issue a warning, or suspend or remove accounts that break these rules. Content that may be illegal or put someone at risk is removed and may be reported to the authorities. |

## Privacy policy

| Key | New value |
|---|---|
| `privacyCollectTitle` | What we collect |
| `privacyCollectBody` | Your name, email address and password (stored securely, never in plain text); your role and profile details; your profile photo; teaching certificates if you are a teacher; the posts, photos, comments, likes, reviews and messages you send; your connections, blocks and reports; and a device token so we can send you notifications. We do not collect your location, contacts or payment details, and we do not show ads. |
| `privacyUseTitle` | How we use it |
| `privacyUseBody` | To create and secure your account, show your profile to other members, deliver your messages and notifications, verify teachers, keep the community safe and fix problems. We never sell your personal data or use it for advertising. Trusted providers run the service for us: Supabase (accounts, database and file storage), Google Firebase (push notifications) and Brevo (account emails). |
| `privacySeeTitle` | Who can see what |
| `privacySeeBody` | Your profile, posts, comments and the reviews about you are visible to signed-in members. Messages and chat photos are visible only to you and the person you are chatting with. Certificates are seen only by you and our review team. People you block cannot see your profile. All data is sent over encrypted connections. |
| `privacyChoicesTitle` | Your choices and rights |
| `privacyChoicesBody` | You can edit your profile at any time, choose which notifications you receive in Settings, and block or report anyone. You can delete your account in Settings → Delete account; this permanently deletes your profile, posts, messages and files. You can also request deletion or ask a privacy question at [support email]. The full privacy policy is at [privacy policy URL]. |

## Terms of use

| Key | New value |
|---|---|
| `termsJoinTitle` | Who can join |
| `termsJoinBody` | You must be at least 18 years old to create an account. Each account is either a teacher or a student account. A parent arranging Quran lessons for a child uses their own account and remains responsible for those arrangements. |
| `termsAccountTitle` | Your account |
| `termsAccountBody` | Keep your password secure and your details accurate. You are responsible for activity on your account. Teachers must only upload certificates that are genuinely theirs; false credentials lead to removal. |
| `termsClassesTitle` | Classes and fees |
| `termsClassesBody` | Teachers and students arrange class times, video links and fees directly with each other. Asatiza is not a party to these arrangements, does not handle payments and is not responsible for them. Please take care when paying or meeting anyone you met online. |
| `termsContentTitle` | Your content |
| `termsContentBody` | You own what you post. By posting, you allow Asatiza to store and show it in the app so the service can work. Everything you share must follow our Content policy, and reviews must be honest and based on real experience. |
| `termsEndingTitle` | Ending your account |
| `termsEndingBody` | You can delete your account at any time from Settings. We may remove content, or suspend or close accounts, that break these terms or put others at risk. If we make important changes to these terms, we will tell you in the app. Questions: [support email]. |

## Other

| Key | New value |
|---|---|
| `policyLastUpdated` | Last updated [date the change ships] |

Unchanged: `contentPolicyNote`, `consentPrefix`, `termsLink`, `privacyLink`, `consentAnd`, the policy page titles.
