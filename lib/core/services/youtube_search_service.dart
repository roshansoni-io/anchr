/*
 *
 *  * Copyright (c) 2026 anchr (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:mindful/models/youtube_channel.dart';

/// A single channel result returned from YouTube InnerTube search.
class YoutubeChannelResult {
  const YoutubeChannelResult({
    required this.handle,
    required this.name,
    this.avatarUrl = '',
    this.subscriberLabel = '',
    this.subscriberCount = 0,
  });

  final String handle;
  final String name;
  final String avatarUrl;
  final String subscriberLabel;
  final int subscriberCount;

  String get displayHandle => '@$handle';
}

/// Searches YouTube channels using the public InnerTube search endpoint.
/// No API key is required.
class YoutubeSearchService {
  YoutubeSearchService._();

  static final Uri _searchUri =
      Uri.parse('https://www.youtube.com/youtubei/v1/search');

  // Protobuf filter for type=channel only.
  static const String _channelFilterParams = 'EgIQAg==';
  static const Duration _timeout = Duration(seconds: 10);

  /// Searches YouTube for channels matching [query].
  /// Throws [SocketException], [TimeoutException], or [HttpException] on failure.
  static Future<List<YoutubeChannelResult>> searchChannels(
    String query, {
    int limit = 20,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request = await client.postUrl(_searchUri).timeout(_timeout);
      request.headers
        ..contentType = ContentType.json
        ..set(HttpHeaders.acceptLanguageHeader, 'en-US,en;q=0.9')
        ..set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');

      final body = jsonEncode({
        'context': {
          'client': {
            'clientName': 'WEB',
            'clientVersion': '2.20250101.00.00',
            'hl': 'en',
            'gl': 'US',
          },
        },
        'query': trimmed,
        'params': _channelFilterParams,
      });

      final bytes = utf8.encode(body);
      request.contentLength = bytes.length;
      request.add(bytes);

      final response = await request.close().timeout(_timeout);
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw HttpException(
          'YouTube search returned HTTP ${response.statusCode}',
          uri: _searchUri,
        );
      }

      final raw = await response.transform(utf8.decoder).join().timeout(_timeout);
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return const [];

      return parseChannels(json, limit: limit);
    } finally {
      client.close(force: true);
    }
  }

  /// Extracts normalized [YoutubeChannelResult] items from an InnerTube response.
  static List<YoutubeChannelResult> parseChannels(
    Map<String, dynamic> root, {
    int limit = 20,
  }) {
    final sections = _readList(
      root,
      [
        'contents',
        'twoColumnSearchResultsRenderer',
        'primaryContents',
        'sectionListRenderer',
        'contents',
      ],
    );

    final results = <YoutubeChannelResult>[];
    final seenHandles = <String>{};

    for (final section in sections) {
      if (section is! Map<String, dynamic>) continue;
      final items = _readList(section, ['itemSectionRenderer', 'contents']);
      for (final item in items) {
        if (item is! Map<String, dynamic>) continue;
        final renderer = item['channelRenderer'];
        if (renderer is! Map<String, dynamic>) continue;

        final parsed = _parseChannelRenderer(renderer);
        if (parsed == null) continue;
        if (seenHandles.add(parsed.handle)) {
          results.add(parsed);
          if (results.length >= limit) return results;
        }
      }
    }

    return results;
  }

  static YoutubeChannelResult? _parseChannelRenderer(
    Map<String, dynamic> renderer,
  ) {
    final name = _extractText(renderer['title']);
    final canonicalUrl = _readString(
      renderer,
      ['navigationEndpoint', 'browseEndpoint', 'canonicalBaseUrl'],
    );
    final subscriberText = _extractText(renderer['subscriberCountText']);
    final videoCountText = _extractText(renderer['videoCountText']);

    // Extract handle from canonicalBaseUrl first, falling back to subscriberCountText
    // (YouTube's WEB client sometimes swaps handle into subscriberCountText).
    String handle = '';
    if (canonicalUrl.startsWith('/@')) {
      handle = YoutubeChannel.normalizeHandle('https://www.youtube.com$canonicalUrl');
    }
    if (handle.isEmpty && subscriberText.trim().startsWith('@')) {
      handle = YoutubeChannel.normalizeHandle(subscriberText);
    }
    if (handle.isEmpty) return null;

    // Pick whichever metadata field actually describes subscribers.
    String subscriberLabel = '';
    if (subscriberText.toLowerCase().contains('subscriber')) {
      subscriberLabel = subscriberText;
    } else if (videoCountText.toLowerCase().contains('subscriber')) {
      subscriberLabel = videoCountText;
    }

    final avatarUrl = _extractAvatarUrl(renderer['thumbnail']);
    return YoutubeChannelResult(
      handle: handle,
      name: name,
      avatarUrl: avatarUrl,
      subscriberLabel: subscriberLabel,
      subscriberCount: parseSubscriberCount(subscriberLabel),
    );
  }

  /// Parses strings like `"55.7M subscribers"` or `"1.2K subscribers"` into an int.
  static int parseSubscriberCount(String label) {
    final match = RegExp(
      r'([\d.,]+)\s*([KMB])?',
      caseSensitive: false,
    ).firstMatch(label);
    if (match == null) return 0;

    final number = double.tryParse(match.group(1)!.replaceAll(',', ''));
    if (number == null) return 0;

    final suffix = match.group(2)?.toUpperCase();
    final multiplier = switch (suffix) {
      'K' => 1000,
      'M' => 1000000,
      'B' => 1000000000,
      _ => 1,
    };
    return (number * multiplier).round();
  }

  static String _extractAvatarUrl(dynamic thumbnail) {
    if (thumbnail is! Map<String, dynamic>) return '';
    final list = thumbnail['thumbnails'];
    if (list is! List || list.isEmpty) return '';

    final last = list.last;
    if (last is! Map<String, dynamic>) return '';
    final url = last['url']?.toString().trim() ?? '';
    if (url.isEmpty) return '';
    return url.startsWith('//') ? 'https:$url' : url;
  }

  static String _extractText(dynamic node) {
    if (node is! Map<String, dynamic>) return '';
    final simple = node['simpleText']?.toString();
    if (simple != null && simple.isNotEmpty) return simple.trim();

    final runs = node['runs'];
    if (runs is List) {
      return runs
          .whereType<Map<String, dynamic>>()
          .map((e) => e['text']?.toString() ?? '')
          .join()
          .trim();
    }
    return '';
  }

  static dynamic _readPath(Map<String, dynamic> root, List<String> path) {
    dynamic current = root;
    for (final key in path) {
      if (current is Map<String, dynamic>) {
        current = current[key];
      } else {
        return null;
      }
    }
    return current;
  }

  static List<dynamic> _readList(Map<String, dynamic> root, List<String> path) {
    final value = _readPath(root, path);
    return value is List ? value : const [];
  }

  static String _readString(Map<String, dynamic> root, List<String> path) =>
      _readPath(root, path)?.toString().trim() ?? '';
}
