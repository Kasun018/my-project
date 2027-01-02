import 'dart:convert';
import 'dart:io';
import '../models/link_item.dart';
import 'link_intelligence.dart';

class LinkMetadata {
  final String? title;
  final String? thumbnailUrl;

  const LinkMetadata({this.title, this.thumbnailUrl});
}

class MetadataService {
  MetadataService._();
  static final MetadataService instance = MetadataService._();

  static final RegExp _ogTitleRegex = RegExp(
    r'''<meta[^>]+(?:property|name)=["'](?:og:title|twitter:title)["'][^>]+content=["']([^"']+)["']''',
    caseSensitive: false,
  );

  static final RegExp _ogImageRegex = RegExp(
    r'''<meta[^>]+(?:property|name)=["'](?:og:image|og:image:secure_url|twitter:image)["'][^>]+content=["']([^"']+)["']''',
    caseSensitive: false,
  );

  static final RegExp _ogImageReversedRegex = RegExp(
    r'''<meta[^>]+content=["']([^"']+)["'][^>]+(?:property|name)=["'](?:og:image|og:image:secure_url|twitter:image)["']''',
    caseSensitive: false,
  );

  static final RegExp _titleRegex = RegExp(
    r'<title[^>]*>(.*?)</title>',
    caseSensitive: false,
    dotAll: true,
  );

  Future<String?> fetchPageTitle(String url) async {
    final meta = await fetchMetadata(url);
    return meta.title;
  }

  Future<LinkMetadata> fetchMetadata(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return const LinkMetadata();
    }

    final instantThumb = UrlHelper.instantThumbnailUrl(url);

    // Spotify oEmbed gives clean album/track/playlist artwork quickly.
    String? spotifyThumb;
    String? spotifyTitle;
    if (uri.host.toLowerCase().contains('spotify.com')) {
      final sp = await _fetchSpotifyOembed(url);
      spotifyThumb = sp.thumbnailUrl;
      spotifyTitle = sp.title;
      if (spotifyThumb != null && spotifyTitle != null) {
        return LinkMetadata(title: spotifyTitle, thumbnailUrl: spotifyThumb);
      }
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4)
      ..autoUncompress = true;

    try {
      final request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 4));
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 LinkVault/1.3',
      );
      request.headers.set(
        HttpHeaders.acceptHeader,
        'text/html,application/xhtml+xml',
      );
      // Never send cookies when fetching metadata.
      request.cookies.clear();

      final response = await request.close().timeout(const Duration(seconds: 4));
      if (response.statusCode < 200 || response.statusCode >= 400) {
        return LinkMetadata(
          title: spotifyTitle,
          thumbnailUrl: instantThumb ?? spotifyThumb,
        );
      }

      final contentType = response.headers.contentType?.mimeType ?? '';
      if (contentType.isNotEmpty &&
          !contentType.contains('html') &&
          !contentType.contains('xml') &&
          !contentType.contains('text')) {
        return LinkMetadata(
          title: spotifyTitle,
          thumbnailUrl: instantThumb ?? spotifyThumb,
        );
      }

      // Read only up to 80 KB so large pages stay fast and lightweight.
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 4))) {
        bytes.addAll(chunk);
        if (bytes.length >= 81920) break;
      }

      final html = utf8.decode(bytes, allowMalformed: true);
      final ogMatch = _ogTitleRegex.firstMatch(html);
      final rawTitle =
          spotifyTitle ?? ogMatch?.group(1) ?? _titleRegex.firstMatch(html)?.group(1);

      String? cleanedTitle;
      if (rawTitle != null) {
        final decoded = _decodeHtmlEntities(rawTitle)
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        final cleaned = LinkIntelligence.cleanPageTitle(decoded, url: url);
        if (cleaned.isNotEmpty) {
          cleanedTitle =
              cleaned.length > 140 ? '${cleaned.substring(0, 137)}...' : cleaned;
        }
      }

      final rawImg = instantThumb ??
          spotifyThumb ??
          _ogImageRegex.firstMatch(html)?.group(1) ??
          _ogImageReversedRegex.firstMatch(html)?.group(1);
      final resolvedThumb = _resolveImageUrl(rawImg, uri);

      return LinkMetadata(title: cleanedTitle, thumbnailUrl: resolvedThumb);
    } catch (_) {
      return LinkMetadata(
        title: spotifyTitle,
        thumbnailUrl: instantThumb ?? spotifyThumb,
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<LinkMetadata> _fetchSpotifyOembed(String url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4)
      ..autoUncompress = true;
    try {
      final endpoint = Uri.parse(
        'https://open.spotify.com/oembed?url=${Uri.encodeQueryComponent(url)}',
      );
      final request =
          await client.getUrl(endpoint).timeout(const Duration(seconds: 4));
      request.cookies.clear();
      final response = await request.close().timeout(const Duration(seconds: 4));
      if (response.statusCode != 200) return const LinkMetadata();
      final body = await utf8.decoder.bind(response).join();
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return LinkMetadata(
          title: (decoded['title'] as String?)?.trim(),
          thumbnailUrl: (decoded['thumbnail_url'] as String?)?.trim(),
        );
      }
      return const LinkMetadata();
    } catch (_) {
      return const LinkMetadata();
    } finally {
      client.close(force: true);
    }
  }

  String? _resolveImageUrl(String? raw, Uri baseUri) {
    if (raw == null || raw.trim().isEmpty) return null;
    final clean = _decodeHtmlEntities(raw.trim());
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return clean;
    }
    if (clean.startsWith('//')) {
      return '${baseUri.scheme}:$clean';
    }
    try {
      return baseUri.resolve(clean).toString();
    } catch (_) {
      return null;
    }
  }

  String _decodeHtmlEntities(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&ndash;', '–')
        .replaceAll('&mdash;', '—')
        .replaceAll('&hellip;', '...');
  }
}
