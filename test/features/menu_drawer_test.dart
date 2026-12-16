import 'package:asatiza/core/theme/app_theme.dart';
import 'package:asatiza/core/widgets/confirm_sheet.dart';
import 'package:asatiza/core/widgets/post_card.dart';
import 'package:asatiza/features/feed/presentation/home_screen.dart';
import 'package:asatiza/features/profile/logic/certificate_status.dart';
import 'package:asatiza/features/profile/logic/certificate_status_rules.dart';
import 'package:asatiza/features/profile/presentation/my_posts_screen.dart';
import 'package:asatiza/features/profile/presentation/widgets/certificate_status_card.dart';
import 'package:asatiza/features/profile/presentation/widgets/menu_drawer.dart';
import 'package:asatiza/features/settings/presentation/settings_screen.dart';
import 'package:asatiza/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/data/mock_profiles.dart';
import '../helpers/test_app.dart';

void main() {
  group('CertificateStatusRules', () {
    const rules = CertificateStatusRules();

    test('no certificate, not verified → none', () {
      expect(
        rules.statusOf(isVerified: false, certificateCount: 0),
        CertificateStatus.none,
      );
    });

    test('certificate, not verified → in review', () {
      expect(
        rules.statusOf(isVerified: false, certificateCount: 1),
        CertificateStatus.inReview,
      );
    });

    test('verified → approved, with or without a stored file', () {
      expect(
        rules.statusOf(isVerified: true, certificateCount: 1),
        CertificateStatus.approved,
      );
      expect(
        rules.statusOf(isVerified: true, certificateCount: 0),
        CertificateStatus.approved,
      );
    });
  });

  group('CertificateStatusCard', () {
    Future<void> pump(
      WidgetTester tester,
      CertificateStatus status, {
      VoidCallback? onUpload,
      VoidCallback? onOpen,
    }) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CertificateStatusCard(
            status: status,
            onUpload: onUpload ?? () {},
            onOpenCertificate: onOpen,
          ),
        ),
      ),
    );

    testWidgets('none: invite and Upload certificate', (tester) async {
      var uploads = 0;
      await pump(tester, CertificateStatus.none, onUpload: () => uploads++);
      expect(find.text('Get the Verified badge'), findsOneWidget);
      await tester.tap(find.text('Upload certificate'));
      expect(uploads, 1);
    });

    testWidgets('in review: chip, message and Open certificate', (
      tester,
    ) async {
      var opens = 0;
      await pump(tester, CertificateStatus.inReview, onOpen: () => opens++);
      expect(find.text('In review'), findsOneWidget);
      expect(find.textContaining('checking your certificate'), findsOneWidget);
      await tester.tap(find.text('Open certificate'));
      expect(opens, 1);
    });

    testWidgets('approved: Verified teacher, no buttons', (tester) async {
      await pump(tester, CertificateStatus.approved);
      expect(find.text('Verified teacher'), findsOneWidget);
      expect(find.text('Upload certificate'), findsNothing);
      expect(find.text('Open certificate'), findsNothing);
    });
  });

  group('menu drawer', () {
    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.bySemanticsLabel('Open menu'));
      await tester.pumpAndSettle();
      expect(find.byType(MenuDrawer), findsOneWidget);
    }

    testWidgets('student: activity, Learning switch, safety, Log out', (
      tester,
    ) async {
      final app = TestApp();
      await app.startSignedIn(tester);
      await openMenu(tester);
      expect(find.text('View profile'), findsOneWidget);
      expect(find.text('MY ACTIVITY'), findsOneWidget);
      expect(find.text('My posts'), findsOneWidget);
      expect(find.text('Connections'), findsOneWidget);
      expect(find.text('Looking for a teacher'), findsOneWidget);
      expect(find.text('Reviews'), findsNothing);
      expect(find.text('VERIFICATION'), findsNothing);
      await tester.ensureVisible(find.text('Terms of use'));
      expect(find.text('Blocked users'), findsOneWidget);
      expect(find.text('Log out'), findsOneWidget);
      expect(find.text('Asatiza 1.0.0'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('teacher: Reviews and Verification card, no switch', (
      tester,
    ) async {
      final app = TestApp();
      await app.startSignedIn(tester, teacher: true);
      await openMenu(tester);
      expect(find.text('Reviews'), findsOneWidget);
      expect(find.text('VERIFICATION'), findsOneWidget);
      expect(find.byType(CertificateStatusCard), findsOneWidget);
      expect(find.text('Looking for a teacher'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('a row closes the menu and opens its screen', (tester) async {
      final app = TestApp();
      await app.startSignedIn(tester);
      await openMenu(tester);
      await tapText(tester, 'Settings');
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byType(MenuDrawer), findsNothing);
      await app.stop(tester);
    });

    testWidgets('Log out asks first', (tester) async {
      final app = TestApp();
      await app.startSignedIn(tester);
      await openMenu(tester);
      await tapText(tester, 'Log out');
      expect(find.byType(ConfirmSheet), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('Delete account is in the footer and asks first', (
      tester,
    ) async {
      final app = TestApp();
      await app.startSignedIn(tester);
      await openMenu(tester);
      await tapText(tester, 'Delete account');
      expect(find.text('Delete your account?'), findsOneWidget);
      await tapText(tester, 'Cancel');
      expect(find.byType(MenuDrawer), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('My posts opens all own posts; menu → delete asks first', (
      tester,
    ) async {
      final app = TestApp();
      await app.startSignedIn(tester);
      await openMenu(tester);
      await tapText(tester, 'My posts');
      expect(find.byType(MyPostsScreen), findsOneWidget);
      expect(find.byType(MenuDrawer), findsNothing);
      final before = tester.widgetList(find.byType(PostCard)).length;
      expect(before, greaterThan(0));
      expect(
        tester
            .widgetList<PostCard>(find.byType(PostCard))
            .every((c) => c.post.authorId == MockIds.ayesha),
        isTrue,
      );

      await tester.tap(find.byTooltip('Post options').first);
      await tester.pumpAndSettle();
      // PHASE_015: own post menu, then the confirm sheet.
      expect(find.text('Edit post'), findsOneWidget);
      expect(find.text('Report post'), findsNothing);
      await tester.tap(find.text('Delete post'));
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmSheet), findsOneWidget);
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(tester.widgetList(find.byType(PostCard)).length, before - 1);
      await app.stop(tester);
    });

    testWidgets('✕ and Android back close the menu', (tester) async {
      final app = TestApp();
      await app.startSignedIn(tester);
      await openMenu(tester);
      await tester.tap(find.byTooltip('Close menu'));
      await tester.pumpAndSettle();
      expect(find.byType(MenuDrawer), findsNothing);

      await openMenu(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MenuDrawer), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('opens from the Chats tab too', (tester) async {
      final app = TestApp();
      await app.startSignedIn(tester);
      await tester.tap(find.bySemanticsLabel('Chats'));
      await tester.pumpAndSettle();
      await openMenu(tester);
      await app.stop(tester);
    });
  });
}
