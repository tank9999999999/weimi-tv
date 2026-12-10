import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'env.dart';

/// 一条资源线路（一个苹果CMS接口）
class SiteConfig {
  const SiteConfig({
    required this.name,
    required this.api,
    this.xmlApi = '',
    this.headers = const <String, String>{},
    this.playHeaders = const <String, String>{},
    this.enabled = true,
  });

  final String name;
  final String api;
  final String xmlApi;

  /// 仅用于接口请求的 header
  final Map<String, String> headers;

  /// 仅用于播放请求的 header（默认空，只带 UA）
  final Map<String, String> playHeaders;

  final bool enabled;

  factory SiteConfig.fromJson(Map<String, dynamic> j) {
    Map<String, String> readMap(dynamic v) {
      final out = <String, String>{};
      if (v is Map) {
        v.forEach((k, val) {
          if (val != null) out[k.toString()] = val.toString();
        });
      }
      return out;
    }

    return SiteConfig(
      name: (j['name'] ?? '资源站').toString(),
      api: (j['api'] ?? '').toString(),
      xmlApi: (j['xml'] ?? '').toString(),
      headers: readMap(j['headers']),
      playHeaders: readMap(j['play_headers']),
      enabled: j['enabled'] == null ? true : j['enabled'] == true,
    );
  }
}

class UpdateInfo {
  const UpdateInfo({
    this.versionCode = 1,
    this.versionName = '',
    this.apkUrl = '',
    this.force = false,
    this.changelog = '',
  });

  final int versionCode;
  final String versionName;
  final String apkUrl;
  final bool force;
  final String changelog;

  bool get hasNew => versionCode > Env.versionCode && apkUrl.isNotEmpty;

  factory UpdateInfo.fromJson(Map<String, dynamic> j) => UpdateInfo(
        versionCode:
            int.tryParse('${j['version_code'] ?? Env.versionCode}') ??
                Env.versionCode,
        versionName: '${j['version_name'] ?? ''}',
        apkUrl: '${j['apk_url'] ?? ''}',
        force: j['force'] == true,
        changelog: '${j['changelog'] ?? ''}',
      );
}

/// 远程配置：整个 APP 的行为都由这个 JSON 决定
class AppConfig {
  const AppConfig({
    required this.appName,
    required this.notice,
    required this.sites,
    required this.update,
    required this.hotKeywords,
    required this.autoPlay,
    required this.defaultSpeed,
  });

  final String appName;
  final String notice;
  final List<SiteConfig> sites;
  final UpdateInfo update;
  final List<String> hotKeywords;
  final bool autoPlay;
  final double defaultSpeed;

  /// 内置兜底配置：GitHub 拉不到时也能直接用
  static AppConfig fallback() => const AppConfig(
        appName: '影视聚合',
        notice: '本APP只做接口聚合展示，不存储任何视频文件；某条线路失效时换另一个资源站即可。',
        sites: <SiteConfig>[
          SiteConfig(
            name: '如意资源',
            api: 'https://xyezy.com/api.php/provide/vod/',
            xmlApi: 'https://xyezy.com/api.php/provide/vod/at/xml/',
          ),
          SiteConfig(
            name: '维秘资源',
            api: 'https://api.weimi11.xyz/api.php/provide/vod/',
            xmlApi: 'https://api.weimi11.xyz/api.php/provide/vod/at/xml/',
          ),
        ],
        update: UpdateInfo(),
        hotKeywords: <String>['强奸乱伦', '主播', '人妻', '剧情', '制服', '熟女'],
        autoPlay: true,
        defaultSpeed: 1.0,
      );

  factory AppConfig.fromJson(Map<String, dynamic> j) {
    final sites = <SiteConfig>[];
    final rawSites = j['sites'];
    if (rawSites is List) {
      for (final e in rawSites) {
        if (e is Map) {
          final s = SiteConfig.fromJson(Map<String, dynamic>.from(e));
          if (s.enabled && s.api.trim().isNotEmpty) sites.add(s);
        }
      }
    }
    if (sites.isEmpty) {
      final single = (j['api'] ?? '').toString();
      if (single.trim().isNotEmpty) {
        sites.add(SiteConfig(
            name: (j['name'] ?? '默认线路').toString(), api: single));
      }
    }
    if (sites.isEmpty) return AppConfig.fallback();

    final hot = <String>[];
    final rawHot = j['hot_keywords'];
    if (rawHot is List) {
      for (final e in rawHot) {
        final s = e.toString().trim();
        if (s.isNotEmpty) hot.add(s);
      }
    }

    final rawUpdate = j['update'];
    final player = j['player'];

    return AppConfig(
      appName: (j['app_name'] ?? '影视聚合').toString(),
      notice: (j['notice'] ?? '').toString(),
      sites: sites,
      update: rawUpdate is Map
          ? UpdateInfo.fromJson(Map<String, dynamic>.from(rawUpdate))
          : const UpdateInfo(),
      hotKeywords: hot.isEmpty ? AppConfig.fallback().hotKeywords : hot,
      autoPlay: (player is Map ? player['auto_play'] : null) != false,
      defaultSpeed: double.tryParse(
              '${player is Map ? (player['default_speed'] ?? 1.0) : 1.0}') ??
          1.0,
    );
  }
}

/// 配置仓库：GitHub 拉取 -> 本地缓存 -> 失败回退
class ConfigRepository {
  ConfigRepository._();
  static final ConfigRepository instance = ConfigRepository._();

  static const String _kCache = 'remote_config_v2';
  static const String _kCacheAt = 'remote_config_at_v2';
  static const String _kSiteIndex = 'site_index_v2';

  AppConfig _config = AppConfig.fallback();
  String status = '内置配置';
  DateTime? fetchedAt;

  AppConfig get config => _config;

  Future<void> loadLocal() async {
    final p = await SharedPreferences.getInstance();
    final cache = p.getString(_kCache);
    if (cache == null || cache.isEmpty) return;
    try {
      _config = AppConfig.fromJson(jsonDecode(cache) as Map<String, dynamic>);
      status = '本地缓存';
      final at = p.getInt(_kCacheAt);
      if (at != null) {
        fetchedAt = DateTime.fromMillisecondsSinceEpoch(at);
        status = '本地缓存 · ${_fmt(fetchedAt!)}';
      }
    } catch (_) {
      _config = AppConfig.fallback();
    }
  }

  Future<bool> refresh() async {
    for (final url in Env.configUrls) {
      try {
        final res = await http.get(
          Uri.parse(url),
          headers: <String, String>{
            'User-Agent': Env.ua,
            'Cache-Control': 'no-cache',
          },
        ).timeout(const Duration(seconds: 8));
        if (res.statusCode != 200) continue;
        // 去掉 UTF-8 BOM：Windows 编辑器（记事本/VS Code with BOM）保存的 JSON 带 BOM，
        // 直接 startsWith('{') 会失败 → 远程配置永远拉不到
        String body = utf8.decode(res.bodyBytes, allowMalformed: true);
        if (body.startsWith('\uFEFF')) body = body.substring(1);
        body = body.trim();
        if (!body.startsWith('{')) continue;
        final json = jsonDecode(body) as Map<String, dynamic>;
        _config = AppConfig.fromJson(json);
        fetchedAt = DateTime.now();
        status = '远程配置 · ${_fmt(fetchedAt!)}';
        final p = await SharedPreferences.getInstance();
        await p.setString(_kCache, body);
        await p.setInt(_kCacheAt, fetchedAt!.millisecondsSinceEpoch);
        return true;
      } catch (_) {
        continue;
      }
    }
    return false;
  }

  Future<int> loadSiteIndex() async {
    final p = await SharedPreferences.getInstance();
    final i = p.getInt(_kSiteIndex) ?? 0;
    if (i < 0 || i >= _config.sites.length) return 0;
    return i;
  }

  Future<void> saveSiteIndex(int i) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kSiteIndex, i);
  }

  static String _fmt(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.month}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }
}

/// 全局运行时状态
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState i = AppState._();

  AppConfig config = AppConfig.fallback();
  int siteIndex = 0;
  String configStatus = '内置配置';
  List<String> hotKeywords = const <String>[];
  DateTime? configTime;

  int get siteCount => config.sites.length;

  SiteConfig siteOf(int i) {
    if (config.sites.isEmpty) return AppConfig.fallback().sites.first;
    final int n = config.sites.length;
    final int k = i < 0 ? 0 : (i >= n ? n - 1 : i);
    return config.sites[k];
  }

  /// 按索引取一个独立的接口客户端（两个站互不影响）
  ApiClient apiOf(int i) {
    final s = siteOf(i);
    return ApiClient(baseUrl: s.api, headers: s.headers);
  }

  ApiClient get api => apiOf(siteIndex);

  /// 从 api 地址反查站点索引（收藏/历史定位用）
  int indexOfApi(String api) {
    if (api.isEmpty) return siteIndex;
    final String k = ApiClient.normalize(api);
    for (var i = 0; i < config.sites.length; i++) {
      if (ApiClient.normalize(config.sites[i].api) == k) return i;
    }
    return siteIndex;
  }

  void applyConfig(AppConfig cfg, {String? status, DateTime? at}) {
    config = cfg;
    hotKeywords = cfg.hotKeywords;
    configStatus = status ?? configStatus;
    configTime = at ?? configTime;
    if (siteIndex >= cfg.sites.length) siteIndex = 0;
    notifyListeners();
  }

  void setSite(int i) {
    if (i < 0 || i >= config.sites.length) return;
    siteIndex = i;
    notifyListeners();
  }
}
