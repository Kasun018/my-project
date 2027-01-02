import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:linkvault/main.dart';
import 'package:linkvault/models/link_item.dart';
import 'package:linkvault/services/link_intelligence.dart';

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

  group('LinkIntelligence', () {
    test('suggests appropriate folder for known sites and custom folders', () {
      const custom = LinkCategory(
        id: 'cat_recipes',
        name: 'Recipes',
        colorValue: 0xFF3E6E4E,
        iconKey: 'folder',
      );
      final categories = [...LinkCategory.defaults, custom];

      expect(
        LinkIntelligence.suggestCategoryId(
          'https://www.youtube.com/watch?v=abc',
          categories: categories,
        ),
        'entertainment',
      );
      expect(
        LinkIntelligence.suggestCategoryId(
          'https://docs.flutter.dev/ui',
          categories: categories,
        ),
        'study',
      );
      expect(
        LinkIntelligence.suggestCategoryId(
          'https://github.com/Kasun018/my-project',
          categories: categories,
        ),
        'tools',
      );
      expect(
        LinkIntelligence.suggestCategoryId(
          'https://example.org/best-pasta-recipes',
          categories: categories,
        ),
        'cat_recipes',
      );
    });

    test('cleans noisy trailing suffixes from fetched page titles', () {
      expect(
        LinkIntelligence.cleanPageTitle('Calm UI Design - YouTube'),
        'Calm UI Design',
      );
      expect(
        LinkIntelligence.cleanPageTitle('(4) Messages | LinkedIn'),
        'Messages',
      );
    });

    test('formats friendly relative timestamps', () {
      final now = DateTime(2027, 1, 2, 14, 0);
      expect(
        LinkIntelligence.friendlyRelativeTime(
          DateTime(2027, 1, 2, 13, 59, 40),
          now: now,
        ),
        'Just now',
      );
      expect(
        LinkIntelligence.friendlyRelativeTime(
          DateTime(2027, 1, 2, 13, 40),
          now: now,
        ),
        '20m ago',
      );
      expect(
        LinkIntelligence.friendlyRelativeTime(
          DateTime(2027, 1, 1, 18, 0),
          now: now,
        ),
        'Yesterday',
      );
      expect(
        LinkIntelligence.friendlyRelativeTime(
          DateTime(2026, 12, 20, 9, 0),
          now: now,
        ),
        'Dec 20, 2026',
      );
    });

    test('supports natural smart search keywords', () {
      final now = DateTime(2027, 1, 2, 14, 0);
      final pinnedToday = LinkItem(
        id: '1',
        title: 'HCI Principles',
        url: 'https://nngroup.com/articles/ten-usability-heuristics/',
        note: 'Good reference',
        isFavorite: true,
        createdAt: DateTime(2027, 1, 2, 9, 0),
        updatedAt: DateTime(2027, 1, 2, 9, 0),
      );

      expect(
        LinkIntelligence.matchesSmartQuery(pinnedToday, 'Study', 'today pinned', now: now),
        isTrue,
      );
      expect(
        LinkIntelligence.matchesSmartQuery(pinnedToday, 'Study', 'yesterday', now: now),
        isFalse,
      );
      expect(
        LinkIntelligence.matchesSmartQuery(pinnedToday, 'Study', 'notes heuristics', now: now),
        isTrue,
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

  testWidgets('LinkVault renders empty state, selects reminder, and adds a link', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const LinkVaultApp());
    await tester.pumpAndSettle();

    expect(find.text('LinkVault'), findsOneWidget);
    expect(find.text('Save your first important link'), findsOneWidget);

    await tester.tap(find.text('Add Link').first);
    await tester.pumpAndSettle();

    expect(find.text('Save a link'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'https://flutter.dev',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Flutter Home',
    );

    await tester.ensureVisible(find.text('In 1 hour'));
    await tester.tap(find.text('In 1 hour'));
    await tester.pumpAndSettle();
    expect(find.textContaining('We’ll nudge you'), findsOneWidget);

    await tester.ensureVisible(find.text('Save link'));
    await tester.tap(find.text('Save link'));
    await tester.pumpAndSettle();

    expect(find.text('Flutter Home'), findsOneWidget);
    expect(find.text('Chrome'), findsOneWidget);
  });

  testWidgets('Settings sheet stays open while toggling switches', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const LinkVaultApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Privacy & lock'), findsOneWidget);

    final hideToggle = find.text('Hide previews & screenshots');
    await tester.ensureVisible(hideToggle);
    await tester.tap(hideToggle);
    await tester.pumpAndSettle();

    // Sheet remains visible after toggling.
    expect(find.text('Settings'), findsOneWidget);
    final footer = find.text('LinkVault v1.3.1 · Encrypted on your phone');
    await tester.scrollUntilVisible(
      footer,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(footer, findsOneWidget);
  });

  group('v1.3.0 Smart Routing & Thumbnails', () {
    test('detects YouTube IDs, instant thumbnails, and media platforms', () {
      expect(
        UrlHelper.extractYouTubeId('https://youtu.be/dQw4w9WgXcQ?t=12'),
        'dQw4w9WgXcQ',
      );
      expect(
        UrlHelper.instantThumbnailUrl('https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
        'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
      );
      expect(
        UrlHelper.detectPlatformName('https://open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC'),
        'Spotify',
      );
      expect(
        UrlHelper.isMediaUrl('https://open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC'),
        isTrue,
      );
      expect(
        UrlHelper.detectPlatformName('https://example.com/song.mp3'),
        'VLC',
      );
      expect(
        UrlHelper.detectPlatformName('https://github.com/Kasun018/my-project'),
        isNull,
      );
    });

    test('round-trips autoOpen, repeat, openMode, and thumbnail toggle', () {
      final now = DateTime.utc(2027, 1, 2, 10, 0);
      final item = LinkItem(
        id: 'r1',
        title: 'Focus Mix',
        url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        reminderAt: now,
        reminderAutoOpen: true,
        reminderRepeat: 'weekdays',
        openMode: 'smart',
        thumbnailUrl: 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
        showThumbnail: true,
        createdAt: now,
        updatedAt: now,
      );

      final parsed = LinkItem.fromJson(item.toJson());
      expect(parsed.reminderAutoOpen, isTrue);
      expect(parsed.reminderRepeat, 'weekdays');
      expect(parsed.openMode, 'smart');
      expect(parsed.shouldDisplayThumbnail(false), isTrue);
      expect(parsed.copyWith(showThumbnail: false).shouldDisplayThumbnail(true), isFalse);
    });
  });
}
