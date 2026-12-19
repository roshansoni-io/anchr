/*
 *
 *  * Copyright (c) 2026 anchr (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

/// Allowlisted YouTube channel for productive mode.
class YoutubeChannel {
  /// Canonical lowercase handle without leading `@`.
  final String handle;

  /// Optional display name for faster MediaSession matching.
  final String name;

  const YoutubeChannel({
    required this.handle,
    this.name = '',
  });

  /// Extracts and normalizes a `@handle` or YouTube channel URL.
  static String normalizeHandle(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return '';

    final lower = value.toLowerCase();
    if (lower.contains('youtube.com/') || lower.contains('youtu.be/')) {
      final atIndex = value.indexOf('/@');
      if (atIndex == -1) return '';
      value = value.substring(atIndex + 2);
      final endMatch = RegExp(r'[/?#&\s]').firstMatch(value);
      if (endMatch != null) value = value.substring(0, endMatch.start);
    }

    while (value.startsWith('@')) {
      value = value.substring(1);
    }
    value = value.trim();
    if (value.contains(RegExp(r'[\s/?#]'))) return '';
    return value.toLowerCase();
  }

  String get displayHandle => '@$handle';

  Map<String, dynamic> toMap() => {
        'handle': handle,
        'name': name,
      };

  factory YoutubeChannel.fromMap(dynamic map) {
    if (map is String) {
      return YoutubeChannel(handle: normalizeHandle(map));
    }
    final data = map as Map<String, dynamic>;
    return YoutubeChannel(
      handle: normalizeHandle(data['handle']?.toString() ?? ''),
      name: data['name']?.toString().trim() ?? '',
    );
  }

  YoutubeChannel copyWith({String? handle, String? name}) => YoutubeChannel(
        handle: handle ?? this.handle,
        name: name ?? this.name,
      );
}
