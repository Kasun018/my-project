import '../models/link_item.dart';

/// Privacy-first, on-device helper that keeps LinkVault feeling thoughtful and
/// human without sending URLs or browsing habits to any external AI service.
class LinkIntelligence {
  static const Map<String, List<String>> _domainHints = {
    'entertainment': [
      'youtube.com',
      'youtu.be',
      'netflix.com',
      'spotify.com',
      'twitch.tv',
      'reddit.com',
      'instagram.com',
      'tiktok.com',
      'vimeo.com',
      'soundcloud.com',
      'imdb.com',
      'pinterest.com',
      'x.com',
      'twitter.com',
      'music.youtube.com',
    ],
    'study': [
      'wikipedia.org',
      'coursera.org',
      'udemy.com',
      'edx.org',
      'khanacademy.org',
      'arxiv.org',
      'scholar.google.com',
      'medium.com',
      'freecodecamp.org',
      'mdn',
      'developer.mozilla.org',
      'docs.flutter.dev',
      'dart.dev',
      'w3schools.com',
      'geeksforgeeks.org',
      'mit.edu',
      'stanford.edu',
      'britannica.com',
      'substack.com',
    ],
    'work': [
      'docs.google.com',
      'drive.google.com',
      'sheets.google.com',
      'slides.google.com',
      'calendar.google.com',
      'meet.google.com',
      'linkedin.com',
      'slack.com',
      'notion.so',
      'figma.com',
      'trello.com',
      'asana.com',
      'jira',
      'linear.app',
      'zoom.us',
      'teams.microsoft.com',
      'office.com',
      'outlook.com',
    ],
    'tools': [
      'github.com',
      'gitlab.com',
      'bitbucket.org',
      'stackoverflow.com',
      'npmjs.com',
      'pub.dev',
      'pypi.org',
      'vercel.com',
      'netlify.com',
      'cloudflare.com',
      'console.cloud.google.com',
      'aws.amazon.com',
      'chatgpt.com',
      'gemini.google.com',
      'claude.ai',
      'canva.com',
      'translate.google.com',
      'regex101.com',
      'tinypng.com',
      'ilovepdf.com',
    ],
    'personal': [
      'amazon.',
      'ebay.com',
      'aliexpress.com',
      'daraz.',
      'booking.com',
      'airbnb.com',
      'maps.google.com',
      'whatsapp.com',
      'telegram.org',
      'gmail.com',
      'mail.google.com',
      'paypal.com',
    ],
  };

  static const Map<String, List<String>> _keywordHints = {
    'entertainment': ['watch', 'video', 'movie', 'music', 'song', 'podcast', 'trailer', 'episode'],
    'study': ['course', 'tutorial', 'guide', 'docs', 'documentation', 'learn', 'lecture', 'paper', 'wiki', 'cheatsheet'],
    'work': ['meeting', 'invoice', 'proposal', 'resume', 'sprint', 'roadmap', 'dashboard', 'report', 'deck'],
    'tools': ['api', 'tool', 'converter', 'generator', 'editor', 'calculator', 'formatter', 'repo', 'issue', 'pull'],
    'personal': ['recipe', 'travel', 'flight', 'hotel', 'health', 'bank', 'order', 'receipt', 'gift'],
  };

  /// Suggests the best matching folder ID based on URL and optional title.
  /// Returns `null` when confidence is low so the user stays in control.
  static String? suggestCategoryId(
    String rawUrl, {
    String title = '',
    required List<LinkCategory> categories,
  }) {
    final normalized = UrlHelper.normalizeUrl(rawUrl) ?? rawUrl;
    final host = UrlHelper.hostFromUrl(normalized).toLowerCase();
    final combined = '$normalized $title'.toLowerCase();

    if (host.isEmpty) return null;

    // 1. Check custom folder names directly against host or title.
    for (final cat in categories) {
      if (cat.isDefault) continue;
      final name = cat.name.trim().toLowerCase();
      if (name.length >= 3 && combined.contains(name)) {
        return cat.id;
      }
    }

    // 2. High-confidence domain rules.
    for (final entry in _domainHints.entries) {
      if (!categories.any((c) => c.id == entry.key)) continue;
      for (final pattern in entry.value) {
        if (host == pattern || host.endsWith('.$pattern') || host.contains(pattern)) {
          return entry.key;
        }
      }
    }

    // 3. Secondary keyword rules on path + title.
    for (final entry in _keywordHints.entries) {
      if (!categories.any((c) => c.id == entry.key)) continue;
      for (final kw in entry.value) {
        if (RegExp('\\b$kw\\b').hasMatch(combined)) {
          return entry.key;
        }
      }
    }

    return null;
  }

  /// Trims noisy trailing site suffixes (like " - YouTube" or " | Medium")
  /// while keeping the human title intact.
  static String cleanPageTitle(String rawTitle, {String? url}) {
    var cleaned = rawTitle.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return cleaned;

    const noisySuffixes = [
      'YouTube',
      'Google Search',
      'Wikipedia',
      'Medium',
      'Stack Overflow',
      'Reddit',
      'GitHub',
      'X',
      'LinkedIn',
      'Notion',
    ];

    for (final suffix in noisySuffixes) {
      final pattern = RegExp(
        r'\s+(?:[-–—|·•])\s*' + RegExp.escape(suffix) + r'$',
        caseSensitive: false,
      );
      if (pattern.hasMatch(cleaned)) {
        final trimmed = cleaned.replaceFirst(pattern, '').trim();
        if (trimmed.length >= 3) {
          cleaned = trimmed;
          break;
        }
      }
    }

    // Remove unread-count prefixes like "(3) " from social/chat tabs.
    cleaned = cleaned.replaceFirst(RegExp(r'^\(\d+\+?\)\s+'), '').trim();

    if (cleaned.isEmpty && url != null) {
      return UrlHelper.suggestTitleFromUrl(url);
    }
    return cleaned;
  }

  /// Human-friendly relative timestamp for link cards and duplicate dialogs.
  static String friendlyRelativeTime(DateTime date, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final diff = ref.difference(date);

    if (diff.inSeconds < 45) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24 &&
        date.year == ref.year &&
        date.month == ref.month &&
        date.day == ref.day) {
      return '${diff.inHours}h ago';
    }

    final today = DateTime(ref.year, ref.month, ref.day);
    final targetDay = DateTime(date.year, date.month, date.day);
    final dayDiff = today.difference(targetDay).inDays;

    if (dayDiff == 0) return 'Today';
    if (dayDiff == 1) return 'Yesterday';
    if (dayDiff > 1 && dayDiff < 7) return '$dayDiff days ago';

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final monthName = months[date.month - 1];
    if (date.year == ref.year) {
      return '$monthName ${date.day}';
    }
    return '$monthName ${date.day}, ${date.year}';
  }

  /// Human-readable reminder phrasing.
  static String friendlyReminderLabel(DateTime dt, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final targetDay = DateTime(dt.year, dt.month, dt.day);
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final amPm = dt.hour >= 12 ? 'PM' : 'AM';
    final timeStr = '$hour12:$minute $amPm';
    final diff = targetDay.difference(today).inDays;

    if (diff == 0) return 'Today, $timeStr';
    if (diff == 1) return 'Tomorrow, $timeStr';

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[dt.month - 1]} ${dt.day}, $timeStr';
  }

  /// Natural multi-word and intent-aware search matching (all on-device).
  /// Supports everyday words like "today", "yesterday", "pinned", "reminder",
  /// and "note" alongside title, domain, URL, note, and folder matching.
  static bool matchesSmartQuery(
    LinkItem item,
    String categoryName,
    String rawQuery, {
    DateTime? now,
  }) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return true;

    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final itemDay = DateTime(
      item.createdAt.year,
      item.createdAt.month,
      item.createdAt.day,
    );
    final daysAgo = today.difference(itemDay).inDays;

    final tokens = query.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
    final haystack =
        '${item.title} ${item.url} ${item.displayHost} ${item.note} $categoryName'
            .toLowerCase();

    for (final token in tokens) {
      if (token == 'today') {
        if (daysAgo != 0) return false;
        continue;
      }
      if (token == 'yesterday') {
        if (daysAgo != 1) return false;
        continue;
      }
      if (token == 'pinned' || token == 'starred' || token == 'favorite' || token == 'favorites') {
        if (!item.isFavorite) return false;
        continue;
      }
      if (token == 'reminder' || token == 'reminders' || token == 'later') {
        if (!item.hasActiveReminder) return false;
        continue;
      }
      if (token == 'noted' || token == 'notes' || token == 'with:note') {
        if (item.note.trim().isEmpty) return false;
        continue;
      }
      if (!haystack.contains(token)) {
        return false;
      }
    }

    return true;
  }

  /// Builds a concise, human summary line for the header.
  static String calmSubtitle({
    required int publicCount,
    required int pinnedCount,
    required int reminderCount,
  }) {
    if (publicCount == 0) {
      return 'A quiet place for links worth keeping';
    }
    final linkWord = publicCount == 1 ? 'link' : 'links';
    if (reminderCount > 0) {
      final remWord = reminderCount == 1 ? 'reminder' : 'reminders';
      return '$publicCount $linkWord · $reminderCount $remWord';
    }
    if (pinnedCount > 0) {
      return '$publicCount $linkWord · $pinnedCount pinned';
    }
    return '$publicCount $linkWord saved';
  }
}
