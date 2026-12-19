/*
 *
 *  * Copyright (c) 2026 anchr (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:mindful/models/youtube_channel.dart';

class YoutubeChannelListConverter
    extends TypeConverter<List<YoutubeChannel>, String> {
  const YoutubeChannelListConverter();

  @override
  List<YoutubeChannel> fromSql(String fromDb) {
    final List<dynamic> list = json.decode(fromDb);
    return list.map(YoutubeChannel.fromMap).toList();
  }

  @override
  String toSql(List<YoutubeChannel> value) =>
      jsonEncode(value.map((e) => e.toMap()).toList());
}
