import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'env.dart';
import 'models.dart';

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// 苹果CMS V10 JSON 接口客户端
class ApiClient {
  ApiClient({
    required String baseUrl,
    Map<String, String>? headers,
    this.timeout = const Duration(seconds: 15),
  })  : baseUrl = normalize(baseUrl),
        headers = headers ?? const <String, String>{};

  final String baseUrl;
  final Map<String, String> headers;
  final Duration timeout;

  /// 把用户填的各种写法规整成 "https://host/api.php/provide/vod/"
  static String normalize(String input) {
    var s = input.trim();
    if (s.isEmpty) return s;
    if (!s.toLowerCase().startsWith('http')) s = 'https://$s';
    final q = s.indexOf('?');
    if (q >= 0) s = s.substring(0, q);
    final hash = s.indexOf('#');
    if (hash >= 0) s = s.substring(0, hash);
    if (!s.endsWith('/')) s = '$s/';
    return s;
  }

  Uri _uri(Map<String, String> params) {
    final base = Uri.parse(baseUrl);
    return base.replace(queryParameters: <String, String>{
      ...base.queryParameters,
      ...params,
    });
  }

  Future<Map<String, dynamic>> _getJson(Map<String, String> params) async {
    final uri = _uri(params);
    http.Response res;
    try {
      res = await http.get(uri, headers: <String, String>{
        'User-Agent': Env.ua,
        'Accept': 'application/json, text/plain, */*',
        ...headers,
      }).timeout(timeout);
    } on TimeoutException {
      throw ApiException('接口超时，请检查网络或切换线路');
    } catch (e) {
      throw ApiException('接口请求失败：$e');
    }

    if (res.statusCode != 200) {
      throw ApiException('接口返回 HTTP ${res.statusCode}');
    }

    var body = utf8.decode(res.bodyBytes, allowMalformed: true);
    if (body.startsWith('\uFEFF')) body = body.substring(1);
    body = body.trim();
    if (body.isEmpty) throw ApiException('接口返回空内容');
    if (!body.startsWith('{') && !body.startsWith('[')) {
      throw ApiException('接口返回的不是 JSON，请确认填的是 JSON 接口地址');
    }
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is List) return <String, dynamic>{'list': decoded};
      throw ApiException('接口数据结构异常');
    } on FormatException {
      throw ApiException('JSON 解析失败');
    }
  }

  /// 列表 / 搜索：ac=detail 才能带封面和集数信息
  Future<VodPage> fetchPage({
    int? typeId,
    String? keyword,
    int page = 1,
    int limit = 24,
    String? filterYear,
    String? filterArea,
  }) async {
    final params = <String, String>{
      'ac': 'detail',
      'pg': '$page',
      'limit': '$limit',
    };
    if (typeId != null && typeId > 0) params['t'] = '$typeId';
    final kw = keyword?.trim() ?? '';
    if (kw.isNotEmpty) params['wd'] = kw;
    if (filterYear != null && filterYear.isNotEmpty) params['year'] = filterYear;
    if (filterArea != null && filterArea.isNotEmpty) params['area'] = filterArea;

    final json = await _getJson(params);
    final rawList = json['list'];
    final list = <Vod>[];
    if (rawList is List) {
      for (final e in rawList) {
        if (e is Map) list.add(Vod.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    final classes = <VodClass>[];
    final rawClasses = json['class'];
    if (rawClasses is List) {
      for (final e in rawClasses) {
        if (e is Map) classes.add(VodClass.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    final int rawPage = asInt(json['page']);
    final int rawCount = asInt(json['pagecount']);
    return VodPage(
      list: list,
      page: rawPage < 1 ? 1 : rawPage,
      pageCount: rawCount < 0 ? 0 : rawCount,
      total: asInt(json['total']),
      classes: classes,
    );
  }

  /// 分类列表：**只有 ac=list 才返回 class 字段**（ac=detail 的响应里没有 class）
  Future<List<VodClass>> fetchClasses() async {
    final json = await _getJson(<String, String>{'ac': 'list'});
    final out = <VodClass>[];
    final raw = json['class'];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) {
          out.add(VodClass.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    return out;
  }

  /// 详情：ac=detail&ids=影片ID
  Future<VodDetail> fetchDetail(int id) async {
    final json = await _getJson(<String, String>{'ac': 'detail', 'ids': '$id'});
    final rawList = json['list'];
    if (rawList is List && rawList.isNotEmpty && rawList.first is Map) {
      return VodDetail.fromJson(
        Map<String, dynamic>.from(rawList.first as Map),
      );
    }
    throw ApiException('没有取到影片详情（ID 可能已下架）');
  }
}
