/// 苹果CMS V10 JSON 接口的数据模型
library;

int asInt(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString().trim()) ?? 0;
}

String asStr(dynamic v) {
  if (v == null) return '';
  final s = v.toString();
  return s == 'null' ? '' : s;
}

/// 影片（列表项 / 详情共用基础字段）
class Vod {
  const Vod({
    required this.id,
    required this.name,
    required this.pic,
    required this.remarks,
    required this.typeName,
    required this.year,
    required this.area,
    required this.score,
    required this.updated,
    this.siteApi = '',
  });

  final int id;
  final String name;
  final String pic;
  final String remarks;
  final String typeName;
  final String year;
  final String area;
  final String score;
  final String updated;

  /// 所属站点接口地址（收藏后能回到正确的站）
  final String siteApi;

  factory Vod.fromJson(Map<String, dynamic> j) => Vod(
        id: asInt(j['vod_id']),
        name: asStr(j['vod_name']),
        pic: asStr(j['vod_pic']).trim().isNotEmpty
            ? asStr(j['vod_pic'])
            : asStr(j['vod_pic_thumb']),
        remarks: asStr(j['vod_remarks']),
        typeName: asStr(j['type_name']),
        year: asStr(j['vod_year']),
        area: asStr(j['vod_area']),
        score: asStr(j['vod_score']),
        updated: asStr(j['vod_time']).isNotEmpty
            ? asStr(j['vod_time'])
            : asStr(j['vod_pubdate']),
      );

  Vod withSite(String api) => Vod(
        id: id,
        name: name,
        pic: pic,
        remarks: remarks,
        typeName: typeName,
        year: year,
        area: area,
        score: score,
        updated: updated,
        siteApi: api,
      );

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'name': name,
        'pic': pic,
        'remarks': remarks,
        'typeName': typeName,
        'year': year,
        'area': area,
        'score': score,
        'updated': updated,
        'siteApi': siteApi,
      };

  static Vod fromMap(Map<String, dynamic> m) => Vod(
        id: asInt(m['id']),
        name: asStr(m['name']),
        pic: asStr(m['pic']),
        remarks: asStr(m['remarks']),
        typeName: asStr(m['typeName']),
        year: asStr(m['year']),
        area: asStr(m['area']),
        score: asStr(m['score']),
        updated: asStr(m['updated']),
        siteApi: asStr(m['siteApi']),
      );
}

/// 分类
class VodClass {
  const VodClass({required this.id, required this.pid, required this.name});
  final int id;
  final int pid;
  final String name;

  factory VodClass.fromJson(Map<String, dynamic> j) => VodClass(
        id: asInt(j['type_id']),
        pid: asInt(j['type_pid']),
        name: asStr(j['type_name']),
      );
}

/// 单集
class PlayEpisode {
  const PlayEpisode({required this.name, required this.url});
  final String name;
  final String url;
}

/// 一条播放线路
class PlaySource {
  const PlaySource({required this.name, required this.episodes});
  final String name;
  final List<PlayEpisode> episodes;

  bool get isEmpty => episodes.isEmpty;
}

/// 分页结果
class VodPage {
  const VodPage({
    required this.list,
    required this.page,
    required this.pageCount,
    required this.total,
    required this.classes,
  });

  final List<Vod> list;
  final int page;
  final int pageCount;
  final int total;
  final List<VodClass> classes;

  bool get hasMore => page < pageCount;

  static const VodPage empty = VodPage(
    list: <Vod>[],
    page: 1,
    pageCount: 0,
    total: 0,
    classes: <VodClass>[],
  );
}

/// 影片详情
class VodDetail {
  const VodDetail({
    required this.vod,
    required this.content,
    required this.blurb,
    required this.actor,
    required this.director,
    required this.lang,
    required this.duration,
    required this.tag,
    required this.scoreAll,
    required this.playNote,
    required this.sources,
  });

  final Vod vod;
  final String content;
  final String blurb;
  final String actor;
  final String director;
  final String lang;
  final String duration;
  final String tag;
  final String scoreAll;
  final String playNote;
  final List<PlaySource> sources;

  factory VodDetail.fromJson(Map<String, dynamic> j) {
    final froms = asStr(j['vod_play_from']).split(r'$$$');
    final urls = asStr(j['vod_play_url']).split(r'$$$');
    final sources = <PlaySource>[];
    final n = froms.length > urls.length ? froms.length : urls.length;
    for (var i = 0; i < n; i++) {
      final fName = i < froms.length ? froms[i].trim() : '';
      final raw = i < urls.length ? urls[i] : '';
      final eps = splitEpisodes(raw);
      if (eps.isEmpty) continue;
      sources.add(PlaySource(
        name: fName.isEmpty ? '线路${i + 1}' : _prettyFrom(fName),
        episodes: eps,
      ));
    }

    return VodDetail(
      vod: Vod.fromJson(j),
      content: _stripHtml(asStr(j['vod_content'])),
      blurb: asStr(j['vod_blurb']),
      actor: asStr(j['vod_actor']),
      director: asStr(j['vod_director']),
      lang: asStr(j['vod_lang']),
      duration: asStr(j['vod_duration']),
      tag: asStr(j['vod_tag']).isNotEmpty
          ? asStr(j['vod_tag'])
          : asStr(j['vod_class']),
      scoreAll: asStr(j['vod_score_all']),
      playNote: asStr(j['vod_play_note']),
      sources: sources,
    );
  }

  /// "HD$http://xxx.m3u8#第2集$http://yyy.m3u8" -> [PlayEpisode, ...]
  static List<PlayEpisode> splitEpisodes(String raw) {
    final out = <PlayEpisode>[];
    if (raw.trim().isEmpty) return out;
    final parts = raw.split('#');
    for (var i = 0; i < parts.length; i++) {
      final item = parts[i].trim();
      if (item.isEmpty) continue;
      String name;
      String url;
      final idx = item.indexOf(r'$');
      if (idx < 0) {
        name = '第${i + 1}集';
        url = item;
      } else {
        name = item.substring(0, idx).trim();
        url = item.substring(idx + 1).trim();
        final extra = url.indexOf(r'$');
        if (extra > 0 && !url.substring(0, extra).startsWith('http')) {
          url = url.substring(0, extra);
        }
      }
      if (name.isEmpty) name = '第${i + 1}集';
      if (url.isEmpty) continue;
      // 只保留直链；解析型地址（需要解析接口）跳过
      if (!url.toLowerCase().startsWith('http')) continue;
      out.add(PlayEpisode(name: name, url: url));
    }
    return out;
  }

  static String _prettyFrom(String from) {
    final String f = from.toLowerCase();
    if (f.contains('m3u8')) return 'M3U8线路';
    if (f == 'videojs') return '直连线路';
    if (f == 'mp4') return 'MP4';
    return from;
  }

  static String _stripHtml(String s) {
    if (s.isEmpty) return '';
    var t = s
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#039;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
    t = t.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return t.trim();
  }
}
