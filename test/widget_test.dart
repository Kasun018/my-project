import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:linkvault/main.dart';
import 'package:linkvault/models/link_item.dart';

void main() {
  group('UrlHelper', () {
    test('extracts clean URL from copied text', () {
      expect(
        UrlHelper.extractFirstUrl('Check this out https://youtube.com/watch?v=123.'),
        'https://youtube.com/watch?v=123',
      );
      expect(
        UrlHelper.extractFirstUrl('github.com/Kasun018/my-project'),
        'https://github.com/Kasun018/my-project',
      );
      expect(UrlHelper.extractFirstUrl('not a link at all'), isNull);
    });

    test('strips tracking parameters while keeping meaningful query params', () {
      expect(
        UrlHelper.hasTrackingParams('https://example.com/post?fbclid=abc123'),
        isTrue,
      );
      expect(
        UrlHelper.cleanTrackingParams(
          'https://www.youtube.com/watch?v=dQw4w9WgXcQ&si=tracking123&utm_source=share',
        ),
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      );
      expect(
        UrlHelper.cleanTrackingParams('https://example.com/page?fbclid=xyz'),
        'https://example.com/page',
      );
    });

    test('normalizes bare domains and suggests title', () {
      expect(
        UrlHelper.normalizeUrl('example.com'),
        'https://example.com',
      );
      expect(
        UrlHelper.suggestTitleFromUrl('https://www.google.com'),
        'Google',
      );
      expect(
        UrlHelper.suggestTitleFromUrl('https://docs.flutter.dev/get-started'),
        'Docs — Get started',
      );
    });
  });

  group('BackupPayload', () {
    test('round-trips categories, private links, and reminders as JSON', () {
      final now = DateTime.utc(2027, 1, 1);
      final remind = DateTime.utc(2027, 1, 2, 9, 0);
      final payload = BackupPayload(
        exportedAt: now,
        categories: const [
          LinkCategory(
            id: 'cat_1',
            name: 'Banking',
            colorValue: 0xFF0D9488,
            iconKey: 'money',
          ),
        ],
        links: [
          LinkItem(
            id: '1',
            title: 'Bank Portal',
            url: 'https://bank.example.com',
            note: 'Reference guide',
            categoryId: 'cat_1',
            isFavorite: true,
            isPrivate: true,
            reminderAt: remind,
            createdAt: now,
            updatedAt: now,
          ),
        ],
      );

      final jsonStr = payload.toPrettyJson();
      expect(BackupPayload.isEncryptedEnvelope(jsonStr), isFalse);

      final parsed = BackupPayload.parse(jsonStr);
      expect(parsed.categories.length, 1);
      expect(parsed.categories.first.name, 'Banking');
      expect(parsed.links.length, 1);
      expect(parsed.links.first.title, 'Bank Portal');
      expect(parsed.links.first.isFavorite, isTrue);
      expect(parsed.links.first.isPrivate, isTrue);
      expect(parsed.links.first.reminderAt, remind);
    });

    test('detects encrypted backup envelope', () {
      expect(
        BackupPayload.isEncryptedEnvelope('{"app":"LinkVault","encrypted":true}'),
        isTrue,
      );
    });
  });

  testWidgets('LinkVault renders empty state and adds a link', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const LinkVaultApp());
    await tester.pumpAndSettle();

    expect(find.text('LinkVault'), findsOneWidget);
    expect(find.text('Save your first important link'), findsOneWidget);

    await tester.tap(find.text('Add Link').first);
    await tester.pumpAndSettle();

    expect(find.text('Save New Link'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'https://flutter.dev',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Flutter Home',
    );
    await tester.ensureVisible(find.text('Save Link'));
    await tester.tap(find.text('Save Link'));
    await tester.pumpAndSettle();

    expect(find.text('Flutter Home'), findsOneWidget);
    expect(find.text('Chrome'), findsOneWidget);
  });
}
