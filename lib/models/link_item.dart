import 'dart:convert';
import 'package:material_ui/material_ui.dart';

class LinkCategory {
  final String id;
  final String name;
  final int colorValue;
  final String iconKey;
  final bool isDefault;

  const LinkCategory({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.iconKey,
    this.isDefault = false,
  });

  Color get color => Color(colorValue);
  IconData get icon => categoryIconForKey(iconKey);

  LinkCategory copyWith({
    String? id,
    String? name,
    int? colorValue,
    String? iconKey,
    bool? isDefault,
  }) {
    return LinkCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
      iconKey: iconKey ?? this.iconKey,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'colorValue': colorValue,
        'iconKey': iconKey,
        'isDefault': isDefault,
      };

  factory LinkCategory.fromJson(Map<String, dynamic> json) {
    return LinkCategory(
      id: json['id'] as String? ?? 'general',
      name: json['name'] as String? ?? 'General',
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF4F46E5,
      iconKey: json['iconKey'] as String? ?? 'folder',
      isDefault: json['isDefault'] as bool? ?? false,
    );
  }

  static const List<LinkCategory> defaults = [
    LinkCategory(
      id: 'general',
      name: 'General',
      colorValue: 0xFF57534E, // Warm stone
      iconKey: 'folder',
      isDefault: true,
    ),
    LinkCategory(
      id: 'work',
      name: 'Work',
      colorValue: 0xFF2B6478, // Muted slate blue
      iconKey: 'work',
      isDefault: true,
    ),
    LinkCategory(
      id: 'study',
      name: 'Study',
      colorValue: 0xFF1E5C52, // Deep sage teal
      iconKey: 'school',
      isDefault: true,
    ),
    LinkCategory(
      id: 'personal',
      name: 'Personal',
      colorValue: 0xFF7E5A4E, // Warm clay
      iconKey: 'person',
      isDefault: true,
    ),
    LinkCategory(
      id: 'entertainment',
      name: 'Media',
      colorValue: 0xFFA4484B, // Muted terracotta rose
      iconKey: 'play',
      isDefault: true,
    ),
    LinkCategory(
      id: 'tools',
      name: 'Tools',
      colorValue: 0xFFB06D28, // Warm ochre
      iconKey: 'build',
      isDefault: true,
    ),
  ];
}

const List<int> categoryColorPalette = [
  0xFF1E5C52, // Sage teal
  0xFF2B6478, // Slate blue
  0xFF3E6E4E, // Moss green
  0xFFB06D28, // Warm ochre
  0xFFA4484B, // Muted rose
  0xFF7E5A4E, // Warm clay
  0xFF5E548E, // Soft slate plum
  0xFF57534E, // Warm stone
  0xFF334155, // Deep slate
];

const Map<String, IconData> categoryIcons = {
  'folder': Icons.folder_rounded,
  'work': Icons.work_rounded,
  'school': Icons.school_rounded,
  'person': Icons.person_rounded,
  'play': Icons.play_circle_rounded,
  'build': Icons.build_rounded,
  'shopping': Icons.shopping_bag_rounded,
  'news': Icons.article_rounded,
  'code': Icons.code_rounded,
  'star': Icons.star_rounded,
  'money': Icons.account_balance_wallet_rounded,
  'globe': Icons.public_rounded,
};

IconData categoryIconForKey(String key) {
  return categoryIcons[key] ?? Icons.folder_rounded;
}

class LinkItem {
  final String id;
  final String title;
  final String url;
  final String note;
  final String categoryId;
  final bool isFavorite;
  final bool isPrivate;
  final DateTime? reminderAt;
  final bool reminderAutoOpen;
  final String reminderRepeat; // 'none' | 'daily' | 'weekdays' | 'weekly'
  final String openMode; // 'smart' | 'browser' | 'app'
  final String? thumbnailUrl;
  final bool? showThumbnail; // null = follow global setting
  final DateTime createdAt;
  final DateTime updatedAt;
  final int openCount;

  const LinkItem({
    required this.id,
    required this.title,
    required this.url,
    this.note = '',
    this.categoryId = 'general',
    this.isFavorite = false,
    this.isPrivate = false,
    this.reminderAt,
    this.reminderAutoOpen = false,
    this.reminderRepeat = 'none',
    this.openMode = 'smart',
    this.thumbnailUrl,
    this.showThumbnail,
    required this.createdAt,
    required this.updatedAt,
    this.openCount = 0,
  });

  String get displayHost => UrlHelper.hostFromUrl(url);

  bool get hasActiveReminder =>
      reminderAt != null && reminderAt!.isAfter(DateTime.now());

  String? get resolvedThumbnailUrl {
    if (thumbnailUrl != null && thumbnailUrl!.trim().isNotEmpty) {
      return thumbnailUrl!.trim();
    }
    return UrlHelper.instantThumbnailUrl(url);
  }

  bool shouldDisplayThumbnail(bool globalShow) {
    if (showThumbnail == false) return false;
    final hasThumb = resolvedThumbnailUrl != null && resolvedThumbnailUrl!.isNotEmpty;
    if (!hasThumb) return false;
    return showThumbnail ?? globalShow;
  }

  LinkItem copyWith({
    String? id,
    String? title,
    String? url,
    String? note,
    String? categoryId,
    bool? isFavorite,
    bool? isPrivate,
    DateTime? reminderAt,
    bool clearReminder = false,
    bool? reminderAutoOpen,
    String? reminderRepeat,
    String? openMode,
    String? thumbnailUrl,
    bool clearThumbnail = false,
    bool? showThumbnail,
    bool clearShowThumbnail = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? openCount,
  }) {
    return LinkItem(
      id: id ?? this.id,
      title: title ?? this.title,
      url: url ?? this.url,
      note: note ?? this.note,
      categoryId: categoryId ?? this.categoryId,
      isFavorite: isFavorite ?? this.isFavorite,
      isPrivate: isPrivate ?? this.isPrivate,
      reminderAt: clearReminder ? null : (reminderAt ?? this.reminderAt),
      reminderAutoOpen: reminderAutoOpen ?? this.reminderAutoOpen,
      reminderRepeat: reminderRepeat ?? this.reminderRepeat,
      openMode: openMode ?? this.openMode,
      thumbnailUrl:
          clearThumbnail ? null : (thumbnailUrl ?? this.thumbnailUrl),
      showThumbnail:
          clearShowThumbnail ? null : (showThumbnail ?? this.showThumbnail),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      openCount: openCount ?? this.openCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'url': url,
        'note': note,
        'categoryId': categoryId,
        'isFavorite': isFavorite,
        'isPrivate': isPrivate,
        'reminderAt': reminderAt?.toIso8601String(),
        'reminderAutoOpen': reminderAutoOpen,
        'reminderRepeat': reminderRepeat,
        'openMode': openMode,
        'thumbnailUrl': thumbnailUrl,
        'showThumbnail': showThumbnail,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'openCount': openCount,
      };

  factory LinkItem.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final rawUrl = (json['url'] as String? ?? '').trim();
    final normalized = UrlHelper.normalizeUrl(rawUrl) ?? rawUrl;
    final rawThumb = (json['thumbnailUrl'] as String?)?.trim();
    return LinkItem(
      id: json['id'] as String? ?? '${now.microsecondsSinceEpoch}',
      title: (json['title'] as String? ?? '').trim().isEmpty
          ? UrlHelper.suggestTitleFromUrl(normalized)
          : (json['title'] as String).trim(),
      url: normalized,
      note: (json['note'] as String? ?? '').trim(),
      categoryId: (json['categoryId'] as String? ?? 'general').trim().isEmpty
          ? 'general'
          : (json['categoryId'] as String).trim(),
      isFavorite: json['isFavorite'] as bool? ?? false,
      isPrivate: json['isPrivate'] as bool? ?? false,
      reminderAt: DateTime.tryParse(json['reminderAt'] as String? ?? ''),
      reminderAutoOpen: json['reminderAutoOpen'] as bool? ?? false,
      reminderRepeat: (json['reminderRepeat'] as String? ?? 'none').trim(),
      openMode: (json['openMode'] as String? ?? 'smart').trim(),
      thumbnailUrl: (rawThumb != null && rawThumb.isNotEmpty) ? rawThumb : null,
      showThumbnail: json['showThumbnail'] as bool?,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
      openCount: (json['openCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class UrlHelper {
  static final RegExp _urlInTextRegex = RegExp(
    r'((?:https?:\/\/|www\.)[^\s<>"\]\)]+)',
    caseSensitive: false,
  );

  static final RegExp _bareDomainRegex = RegExp(
    r'^([a-zA-Z0-9-]+\.)+[a-zA-Z]{2,}(?:[\/?#].*)?$',
  );

  static const Set<String> _trackingParams = {
    'fbclid',
    'gclid',
    'dclid',
    'gbraid',
    'wbraid',
    'msclkid',
    'igshid',
    'si',
    'mc_cid',
    'mc_eid',
    'ref_src',
    'ref_url',
    '_hsenc',
    '_hsmi',
    'vero_id',
    'yclid',
    'spm',
    'scm',
    'share_app_id',
    'is_from_webapp',
    'sender_device',
  };

  static bool isTrackingParam(String key) {
    final lower = key.toLowerCase();
    return lower.startsWith('utm_') || _trackingParams.contains(lower);
  }

  static bool hasTrackingParams(String rawUrl) {
    final uri = Uri.tryParse(normalizeUrl(rawUrl) ?? rawUrl);
    if (uri == null || uri.queryParameters.isEmpty) return false;
    return uri.queryParameters.keys.any(isTrackingParam);
  }

  static String cleanTrackingParams(String rawUrl) {
    final normalized = normalizeUrl(rawUrl) ?? rawUrl;
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.queryParametersAll.isEmpty) return normalized;

    final filtered = <String, List<String>>{};
    var removedAny = false;
    uri.queryParametersAll.forEach((key, values) {
      if (isTrackingParam(key)) {
        removedAny = true;
      } else {
        filtered[key] = values;
      }
    });

    if (!removedAny) return normalized;

    if (filtered.isEmpty) {
      return uri.replace(query: '').toString().replaceFirst(RegExp(r'\?$'), '');
    }

    final cleanUri = Uri(
      scheme: uri.scheme,
      userInfo: uri.userInfo,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: uri.path,
      queryParameters: filtered,
      fragment: uri.fragment.isEmpty ? null : uri.fragment,
    );
    return cleanUri.toString();
  }

  static String? extractFirstUrl(String? text) {
    if (text == null) return null;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;

    final match = _urlInTextRegex.firstMatch(trimmed);
    if (match != null) {
      var candidate = match.group(1)!;
      while (candidate.isNotEmpty &&
          (candidate.endsWith('.') ||
              candidate.endsWith(',') ||
              candidate.endsWith(';') ||
              candidate.endsWith(':') ||
              candidate.endsWith('!') ||
              candidate.endsWith('?'))) {
        candidate = candidate.substring(0, candidate.length - 1);
      }
      return normalizeUrl(candidate);
    }

    if (!trimmed.contains(' ') && _bareDomainRegex.hasMatch(trimmed)) {
      return normalizeUrl(trimmed);
    }

    return null;
  }

  static String? normalizeUrl(String? raw) {
    if (raw == null) return null;
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final lower = trimmed.toLowerCase();
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    if (!uri.host.contains('.') && uri.host != 'localhost') return null;
    return uri.toString();
  }

  static String hostFromUrl(String rawUrl) {
    final uri = Uri.tryParse(normalizeUrl(rawUrl) ?? rawUrl);
    if (uri == null || uri.host.isEmpty) return rawUrl;
    var host = uri.host.toLowerCase();
    if (host.startsWith('www.')) host = host.substring(4);
    return host;
  }

  static String faviconUrl(String rawUrl) {
    final host = hostFromUrl(rawUrl);
    if (host.isEmpty || host == 'localhost') return '';
    return 'https://www.google.com/s2/favicons?domain=$host&sz=64';
  }

  static String? extractYouTubeId(String rawUrl) {
    final uri = Uri.tryParse(normalizeUrl(rawUrl) ?? rawUrl);
    if (uri == null || uri.host.isEmpty) return null;
    var host = uri.host.toLowerCase();
    if (host.startsWith('www.')) host = host.substring(4);
    if (host.startsWith('m.')) host = host.substring(2);
    if (host == 'youtu.be') {
      final seg = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '';
      return RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(seg) ? seg : null;
    }
    if (host == 'youtube.com' ||
        host == 'music.youtube.com' ||
        host == 'youtube-nocookie.com') {
      final v = uri.queryParameters['v'];
      if (v != null && RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(v)) return v;
      final segs = uri.pathSegments;
      if (segs.length >= 2 &&
          (segs[0] == 'shorts' || segs[0] == 'embed' || segs[0] == 'live')) {
        return RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(segs[1]) ? segs[1] : null;
      }
    }
    return null;
  }

  static String? instantThumbnailUrl(String rawUrl) {
    final ytId = extractYouTubeId(rawUrl);
    if (ytId != null) {
      return 'https://i.ytimg.com/vi/$ytId/hqdefault.jpg';
    }
    return null;
  }

  static String? detectPlatformName(String rawUrl) {
    final host = hostFromUrl(rawUrl).toLowerCase();
    if (host.contains('open.spotify.com') || host.endsWith('.spotify.com')) {
      return 'Spotify';
    }
    if (host == 'music.youtube.com') return 'YouTube Music';
    if (host == 'youtube.com' ||
        host == 'm.youtube.com' ||
        host == 'youtu.be' ||
        host == 'youtube-nocookie.com') {
      return 'YouTube';
    }
    if (host == 'music.apple.com') return 'Apple Music';
    if (host.endsWith('soundcloud.com')) return 'SoundCloud';
    if (host.endsWith('twitch.tv')) return 'Twitch';
    if (host.endsWith('zoom.us')) return 'Zoom';
    if (host == 'teams.microsoft.com' || host == 'teams.live.com') {
      return 'Teams';
    }
    if (host == 'discord.com' || host == 'discordapp.com') return 'Discord';
    if (host.endsWith('slack.com')) return 'Slack';
    if (host == 't.me' || host == 'telegram.me') return 'Telegram';
    if (host == 'wa.me' || host == 'api.whatsapp.com') return 'WhatsApp';
    if (isDirectMediaUrl(rawUrl)) return 'VLC';
    return null;
  }

  static bool isDirectMediaUrl(String rawUrl) {
    final uri = Uri.tryParse(normalizeUrl(rawUrl) ?? rawUrl);
    if (uri == null) return false;
    return RegExp(
      r'\.(mp3|m4a|wav|ogg|flac|aac|opus|mp4|webm|mov|m3u8)$',
      caseSensitive: false,
    ).hasMatch(uri.path);
  }

  static bool isMediaUrl(String rawUrl) {
    final name = detectPlatformName(rawUrl);
    return name == 'Spotify' ||
        name == 'YouTube' ||
        name == 'YouTube Music' ||
        name == 'Apple Music' ||
        name == 'SoundCloud' ||
        name == 'Twitch' ||
        name == 'VLC' ||
        hostFromUrl(rawUrl).contains('vimeo.com');
  }

  static String suggestTitleFromUrl(String rawUrl) {
    final normalized = normalizeUrl(rawUrl) ?? rawUrl;
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty) return rawUrl;
    var host = uri.host.toLowerCase();
    if (host.startsWith('www.')) host = host.substring(4);
    final parts = host.split('.');
    final base = parts.isNotEmpty ? parts.first : host;
    if (base.isEmpty) return host;
    final formattedHost =
        base[0].toUpperCase() + (base.length > 1 ? base.substring(1) : '');

    final pathSegments =
        uri.pathSegments.where((s) => s.trim().isNotEmpty).toList();
    if (pathSegments.isEmpty) return formattedHost;

    var last = pathSegments.last;
    last = last.replaceAll(RegExp(r'[-_]+'), ' ').trim();
    if (last.length > 3 && last.length <= 42) {
      return '$formattedHost — ${last[0].toUpperCase()}${last.substring(1)}';
    }
    return formattedHost;
  }

  static String compactDisplayUrl(String rawUrl) {
    final uri = Uri.tryParse(normalizeUrl(rawUrl) ?? rawUrl);
    if (uri == null) return rawUrl;
    var host = uri.host;
    if (host.startsWith('www.')) host = host.substring(4);
    final path = uri.path == '/' ? '' : uri.path;
    final combined = '$host$path';
    if (combined.length > 52) {
      return '${combined.substring(0, 49)}...';
    }
    return combined;
  }

  static Color avatarColorForHost(String host) {
    final palette = [
      const Color(0xFF1E5C52), // Sage teal
      const Color(0xFF2B6478), // Slate blue
      const Color(0xFF3E6E4E), // Moss green
      const Color(0xFF7E5A4E), // Warm clay
      const Color(0xFFA4484B), // Muted rose
      const Color(0xFFB06D28), // Warm ochre
      const Color(0xFF57534E), // Warm stone
      const Color(0xFF475569), // Slate
    ];
    final hash = host.codeUnits.fold<int>(0, (acc, c) => acc + c * 31);
    return palette[hash.abs() % palette.length];
  }
}

class BackupPayload {
  final int version;
  final DateTime exportedAt;
  final List<LinkCategory> categories;
  final List<LinkItem> links;

  const BackupPayload({
    this.version = 2,
    required this.exportedAt,
    required this.categories,
    required this.links,
  });

  static bool isEncryptedEnvelope(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      return decoded is Map<String, dynamic> && decoded['encrypted'] == true;
    } catch (_) {
      return false;
    }
  }

  String toPrettyJson() {
    final data = {
      'app': 'LinkVault',
      'version': version,
      'exportedAt': exportedAt.toIso8601String(),
      'categories': categories.map((c) => c.toJson()).toList(),
      'links': links.map((l) => l.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  static BackupPayload parse(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is List) {
      final links = decoded
          .whereType<Map<String, dynamic>>()
          .map(LinkItem.fromJson)
          .where((l) => UrlHelper.normalizeUrl(l.url) != null)
          .toList();
      return BackupPayload(
        exportedAt: DateTime.now(),
        categories: const [],
        links: links,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup JSON format');
    }
    final rawCategories = decoded['categories'];
    final rawLinks = decoded['links'];
    if (rawLinks is! List) {
      throw const FormatException('Backup file is missing the "links" list');
    }
    final categories = rawCategories is List
        ? rawCategories
            .whereType<Map<String, dynamic>>()
            .map(LinkCategory.fromJson)
            .toList()
        : <LinkCategory>[];
    final links = rawLinks
        .whereType<Map<String, dynamic>>()
        .map(LinkItem.fromJson)
        .where((l) => UrlHelper.normalizeUrl(l.url) != null)
        .toList();

    return BackupPayload(
      version: (decoded['version'] as num?)?.toInt() ?? 1,
      exportedAt: DateTime.tryParse(decoded['exportedAt'] as String? ?? '') ??
          DateTime.now(),
      categories: categories,
      links: links,
    );
  }
}

enum LinkSortOrder {
  favoritesFirst,
  newest,
  oldest,
  alphabetical,
  mostOpened,
}

extension LinkSortOrderLabel on LinkSortOrder {
  String get label {
    switch (this) {
      case LinkSortOrder.favoritesFirst:
        return 'Pinned first';
      case LinkSortOrder.newest:
        return 'Newest first';
      case LinkSortOrder.oldest:
        return 'Oldest first';
      case LinkSortOrder.alphabetical:
        return 'Title A–Z';
      case LinkSortOrder.mostOpened:
        return 'Most opened';
    }
  }
}

enum AutoLockTimeout {
  immediately,
  oneMinute,
  fiveMinutes,
}

extension AutoLockTimeoutLabel on AutoLockTimeout {
  String get label {
    switch (this) {
      case AutoLockTimeout.immediately:
        return 'Immediately';
      case AutoLockTimeout.oneMinute:
        return 'After 1 minute';
      case AutoLockTimeout.fiveMinutes:
        return 'After 5 minutes';
    }
  }

  Duration get duration {
    switch (this) {
      case AutoLockTimeout.immediately:
        return Duration.zero;
      case AutoLockTimeout.oneMinute:
        return const Duration(minutes: 1);
      case AutoLockTimeout.fiveMinutes:
        return const Duration(minutes: 5);
    }
  }
}
