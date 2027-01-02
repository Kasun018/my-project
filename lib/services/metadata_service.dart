import 'dart:convert';
import 'dart:io';
import 'link_intelligence.dart';

class MetadataService {
  MetadataService._();
  static final MetadataService instance = MetadataService._();

  static final RegExp _ogTitleRegex = RegExp(
    r'''<meta[^>]+(?:property|name)=["'](?:og:title|twitter:title)["'][^>]+content=["']([^"']+)["']''',
    caseSensitive: false,
  );

  static final RegExp _titleRegex = RegExp(
    r'<title[^>]*>(.*?)</title>',
    caseSensitive: false,
    dotAll: true,
  );

  Future<String?> fetchPageTitle(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return null;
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
        'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 LinkVault/1.2',
      );
      request.headers.set(HttpHeaders.acceptHeader, 'text/html,application/xhtml+xml');
      // Never send cookies when fetching metadata.
      request.cookies.clear();

      final response = await request.close().timeout(const Duration(seconds: 4));
      if (response.statusCode < 200 || response.statusCode >= 400) {
        return null;
      }

      final contentType = response.headers.contentType?.mimeType ?? '';
      if (contentType.isNotEmpty &&
          !contentType.contains('html') &&
          !contentType.contains('xml') &&
          !contentType.contains('text')) {
        return null;
      }

      // Read only up to 64 KB so large pages stay fast and lightweight.
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 4))) {
        bytes.addAll(chunk);
        if (bytes.length >= 65536) break;
      }

      final html = utf8.decode(bytes, allowMalformed: true);
      final ogMatch = _ogTitleRegex.firstMatch(html);
      final rawTitle = ogMatch?.group(1) ?? _titleRegex.firstMatch(html)?.group(1);
      if (rawTitle == null) return null;

      final decoded = _decodeHtmlEntities(rawTitle)
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final cleaned = LinkIntelligence.cleanPageTitle(decoded, url: url);
      if (cleaned.isEmpty || cleaned.length > 140) {
        return cleaned.isEmpty ? null : '${cleaned.substring(0, 137)}...';
      }
      return cleaned;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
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
