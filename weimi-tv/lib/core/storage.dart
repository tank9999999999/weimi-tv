import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// 一条观看记录
class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.name,
    required this.pic,
    required this.episode,
    required this.url,
    required this.siteApi,
    required this.position,
    required this.updatedAt,
  });

  final int id;
  final String name;
  final String pic;
  final String episode;
  final String url;
  final String siteApi;
  final int position; // 秒
  final int updatedAt; // ms

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'pic': pic,
        'episode': episode,
        'url': url,
        'siteApi': siteApi,
        'position': position,
        'updatedAt': updatedAt,
      };

  factory HistoryEntry.fromMap(Map<String, dynamic> m) => HistoryEntry(
        id: asInt(m['id']),
        name: asStr(m['name']),
        pic: asStr(m['pic']),
        episode: asStr(m['episode']),
        url: asStr(m['url']),
        siteApi: asStr(m['siteApi']),
        position: asInt(m['position']),
        updatedAt: asInt(m['updatedAt']),
      );
}

class Store {
  Store._();
  static const String _kFav = 'favorites_v1';
  static const String _kHis = 'history_v1';
  static const String _kSpeed = 'player_speed_v1';

  static Future<List<Vod>> favorites() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kFav);
    if (raw == null || raw.isEmpty) return <Vod>[];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((e) => Vod.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return <Vod>[];
    }
  }

  static Future<bool> isFavorite(int id) async {
    final list = await favorites();
    return list.any((e) => e.id == id);
  }

  /// 返回 true 表示已收藏，false 表示已取消
  static Future<bool> toggleFavorite(Vod v) async {
    final p = await SharedPreferences.getInstance();
    final list = await favorites();
    final exist = list.indexWhere((e) => e.id == v.id);
    if (exist >= 0) {
      list.removeAt(exist);
      await p.setString(
          _kFav, jsonEncode(list.map((e) => e.toMap()).toList()));
      return false;
    }
    list.insert(0, v);
    await p.setString(_kFav, jsonEncode(list.map((e) => e.toMap()).toList()));
    return true;
  }

  static Future<List<HistoryEntry>> history() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kHis);
    if (raw == null || raw.isEmpty) return <HistoryEntry>[];
    try {
      final list = jsonDecode(raw) as List;
      final out = list
          .whereType<Map>()
          .map((e) => HistoryEntry.fromMap(Map<String, dynamic>.from(e)))
          .toList();
      out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return out;
    } catch (_) {
      return <HistoryEntry>[];
    }
  }

  static Future<void> saveHistory(HistoryEntry e) async {
    final p = await SharedPreferences.getInstance();
    final list = await history();
    list.removeWhere((x) => x.id == e.id);
    list.insert(0, e);
    final cut = list.length > 200 ? list.sublist(0, 200) : list;
    await p.setString(
        _kHis, jsonEncode(cut.map((x) => x.toMap()).toList()));
  }

  static Future<void> removeHistory(int id) async {
    final p = await SharedPreferences.getInstance();
    final list = await history();
    list.removeWhere((x) => x.id == id);
    await p.setString(
        _kHis, jsonEncode(list.map((x) => x.toMap()).toList()));
  }

  static Future<void> clearHistory() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kHis);
  }

  static Future<double> speed() async {
    final p = await SharedPreferences.getInstance();
    return p.getDouble(_kSpeed) ?? 1.0;
  }

  static Future<void> setSpeed(double v) async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kSpeed, v);
  }
}
