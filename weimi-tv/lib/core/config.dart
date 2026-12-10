import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'env.dart';

/// 一条资源线路（对应一个苹果CMS接口）
class SiteConfig {
  const SiteConfig({
    required this.name,
    required this.api,
    this.xmlApi = '',
    this.headers = const <String, String>{},
    this.enabled = true,
  });

  final String name;
  final String api;
  final String xmlApi;
  final Map<String, String> headers;
  final bool enabled;

  factory SiteConfig.fromJson(Map<String, dynamic> j) {
    final h = <String, String>{};
    final rawH = j['headers'];
    if (rawH is Map) {
      rawH.forEach((k, v) {
        if (v != null) h[k.toString()] = v.toString();
      });
    }
    return SiteConfig(
      name: (j['name'] ?? '资源线路').toString(),
      api: (j['api'] ?? '').toString(),
      xmlApi: (j['xml'] ?? '').toString(),
      headers: h,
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
        versionCode: int.tryParse('${j['version_code'] ?? Env.versionCode}') ??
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
    required this.showTabBar,
  });

  final String appName;
  final String notice;
  final List<SiteConfig> sites;
  final UpdateInfo update;
  final List<String> hotKeywords;
  final bool autoPlay;
  final double defaultSpeed;
  final bool showTabBar;

  SiteConfig get primarySite =>
      sites.isNotEmpty ? sites.first : AppConfig.fallback().sites.first;

  /// 内置兜底配置：就算 GitHub 拉不到配置，APP 也能直接用
  static AppConfig fallback() => const AppConfig(
        appName: '微米影视',
        notice: '欢迎使用；如遇线路失效，请在「我的 - 资源线路」里切换，或等待配置更新。',
        sites: <SiteConfig>[
          SiteConfig(
            name: '微米资源',
            api: 'https://api.weimi11.xyz/api.php/provide/vod/',
            xmlApi: 'https://api.weimi11.xyz/api.php/provide/vod/at/xml/',
            headers: <String, String>{
              'Referer': 'https://api.weimi11.xyz/',
            },
          ),
        ],
        update: UpdateInfo(),
        hotKeywords: <String>['韩国', '主播', '人妻', '剧情', '制服'],
        autoPlay: true,
        defaultSpeed: 1.0,
        showTabBar: true,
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
    // 兼容极简配置：只写了一个 api 字段
    if (sites.isEmpty) {
      final single = (j['api'] ?? '').toString();
      if (single.trim().isNotEmpty) {
        sites.add(SiteConfig(name: (j['name'] ?? '默认线路').toString(), api: single));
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
      appName: (j['app_name'] ?? '微米影视').toString(),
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
      showTabBar: j['show_tab_bar'] != false,
    );
  }
}

/// 配置仓库：GitHub 拉取 -> 本地缓存 -> 失败回退
class ConfigRepository {
  ConfigRepository._();
  static final ConfigRepository instance = ConfigRepository._();

  static const String _kCache = 'remote_config_v1';
  static const String _kCacheAt = 'remote_config_at_v1';
  static const String _kSiteIndex = 'site_index_v1';

  AppConfig _config = AppConfig.fallback();
  String status = '内置配置';
  DateTime? fetchedAt;

  AppConfig get config => _config;

  /// 先本地加载（不联网，保证秒开）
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

  /// 从 GitHub 拉配置，任何一个镜像成功即写入缓存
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
        final body = utf8.decode(res.bodyBytes, allowMalformed: true).trim();
        if (!body.startsWith('{')) continue;
        final json = jsonDecode(body) as Map<String, dynamic>;
        final cfg = AppConfig.fromJson(json);
        _config = cfg;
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

/// 全局运行时状态（线路切换等）
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState i = AppState._();

  AppConfig config = AppConfig.fallback();
  int siteIndex = 0;
  String configStatus = '内置配置';
  List<String> hotKeywords = const <String>[];
  DateTime? configTime;

  SiteConfig get site {
    if (config.sites.isEmpty) return AppConfig.fallback().sites.first;
    final int n = config.sites.length;
    final int i = siteIndex < 0 ? 0 : (siteIndex >= n ? n - 1 : siteIndex);
    return config.sites[i];
  }

  ApiClient get api => ApiClient(baseUrl: site.api, headers: site.headers);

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
