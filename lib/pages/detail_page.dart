import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/models.dart';
import '../core/storage.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'player_page.dart';

class DetailPage extends StatefulWidget {
  const DetailPage({super.key, required this.vod, this.siteIndex = 0});

  final Vod vod;
  final int siteIndex;

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  VodDetail? _detail;
  bool _loading = true;
  String? _error;
  int _sourceIndex = 0;
  bool _fav = false;
  bool _descOpen = false;
  HistoryEntry? _resume;

  @override
  void initState() {
    super.initState();
    _load();
    _checkFav();
    _loadResume();
  }

  Future<void> _checkFav() async {
    final bool f = await Store.isFavorite(widget.vod.id);
    if (mounted) setState(() => _fav = f);
  }

  Future<void> _loadResume() async {
    final hist = await Store.history();
    final idx = hist.indexWhere((HistoryEntry e) => e.id == widget.vod.id);
    if (idx >= 0 && mounted) setState(() => _resume = hist[idx]);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await AppState.i.apiOf(widget.siteIndex).fetchDetail(widget.vod.id);
      if (!mounted) return;
      setState(() {
        _detail = d;
        _sourceIndex = 0;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  void _play(int sourceIndex, int epIndex) {
    final d = _detail;
    if (d == null) return;
    final src = d.sources[sourceIndex];
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerPage(
          vodId: d.vod.id,
          title: d.vod.name,
          pic: d.vod.pic,
          sourceName: src.name,
          episodes: src.episodes,
          startIndex: epIndex,
          headers: AppState.i.siteOf(widget.siteIndex).playHeaders,
          siteApi: AppState.i.siteOf(widget.siteIndex).api,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Vod vad = _detail?.vod ?? widget.vod;
    final double w = MediaQuery.of(context).size.width;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        actions: <Widget>[
          IconButton(
            tooltip: _fav ? '取消收藏' : '收藏',
            icon: Icon(
              _fav ? Icons.favorite : Icons.favorite_border,
              color: _fav ? kAccent2 : Colors.white,
            ),
            onPressed: () async {
              final bool now = await Store.toggleFavorite(
                  vad.withSite(AppState.i.siteOf(widget.siteIndex).api));
              if (mounted) {
                setState(() => _fav = now);
                toast(context, now ? '已加入收藏' : '已取消收藏');
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          // 顶部封面区
          SizedBox(
            height: 250,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                VodPic(url: vad.pic),
                DecoratedBox(
                  decoration: BoxDecoration(gradient: kTopFade),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Colors.black.withOpacity(0.55),
                        Colors.transparent,
                        Colors.black.withOpacity(0.35),
                      ],
                      stops: const <double>[0, 0.4, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 14,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      SizedBox(
                        width: 96,
                        height: 132,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: VodPic(url: vad.pic),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              vad.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 17,
                                  height: 1.3,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: <Widget>[
                                if (vad.score.isNotEmpty &&
                                    vad.score != '0.0')
                                  _badge('★ ${vad.score}',
                                      color: const Color(0xFFFFB300)),
                                if (vad.year.isNotEmpty) _badge(vad.year),
                                if (vad.area.isNotEmpty) _badge(vad.area),
                                if (vad.typeName.isNotEmpty)
                                  _badge(vad.typeName),
                                if (vad.remarks.isNotEmpty)
                                  _badge(vad.remarks),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (_loading)
            const LoadingView(text: '正在获取播放列表…')
          else if (_error != null)
            ErrorView(message: _error!, onRetry: _load)
          else ...<Widget>[
            // 继续观看
            if (_resume != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    final d = _detail;
                    if (d == null || d.sources.isEmpty) return;
                    // 尽量定位到上次那集
                    var si = 0;
                    var ei = 0;
                    for (var s = 0; s < d.sources.length; s++) {
                      final idx = d.sources[s].episodes
                          .indexWhere((PlayEpisode e) => e.url == _resume!.url);
                      if (idx >= 0) {
                        si = s;
                        ei = idx;
                        break;
                      }
                    }
                    _play(si, ei);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: kAccent.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(Icons.play_arrow_rounded,
                            color: kAccent, size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '继续观看：${_resume!.episode}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12, color: Colors.white70),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // 播放源 + 选集
            if (_detail != null && _detail!.sources.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Text('选集',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                        const SizedBox(width: 8),
                        Text(
                          '共 ${_detail!.sources[_sourceIndex].episodes.length} 集',
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white30),
                        ),
                      ],
                    ),
                    if (_detail!.sources.length > 1) ...<Widget>[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 32,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _detail!.sources.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (BuildContext ctx, int i) {
                            final bool sel = i == _sourceIndex;
                            return GestureDetector(
                              onTap: () => setState(() => _sourceIndex = i),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: sel
                                      ? kAccent
                                      : Colors.white.withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  _detail!.sources[i].name,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: sel
                                        ? Colors.white
                                        : Colors.white60,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (var i = 0;
                            i < _detail!.sources[_sourceIndex].episodes.length;
                            i++)
                          _epButton(i,
                              _detail!.sources[_sourceIndex].episodes[i].name),
                      ],
                    ),
                  ],
                ),
              )
            else
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('该影片暂无可用播放地址',
                    style: TextStyle(color: Colors.white38, fontSize: 13)),
              ),

            // 简介
            if (_detail != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 22, 14, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Text('剧情简介',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                        const Spacer(),
                        if (_detail!.content.isNotEmpty ||
                            _detail!.blurb.isNotEmpty)
                          GestureDetector(
                            onTap: () =>
                                setState(() => _descOpen = !_descOpen),
                            child: Text(
                              _descOpen ? '收起' : '展开',
                              style: const TextStyle(
                                  fontSize: 12, color: kAccent),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      () {
                        final String t = _detail!.content.isNotEmpty
                            ? _detail!.content
                            : _detail!.blurb;
                        return t.isEmpty ? '暂无简介' : t;
                      }(),
                      maxLines: _descOpen ? 100 : 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.7,
                          color: Colors.white54),
                    ),
                    if (_detail!.tag.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _detail!.tag
                            .split(RegExp(r'[,，\s]+'))
                            .where((String s) => s.trim().isNotEmpty)
                            .take(12)
                            .map((String s) => _badge(s))
                            .toList(),
                      ),
                    ],
                    if (_detail!.director.isNotEmpty ||
                        _detail!.actor.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 16),
                      if (_detail!.director.isNotEmpty)
                        _metaLine('导演', _detail!.director),
                      if (_detail!.actor.isNotEmpty)
                        _metaLine('主演', _detail!.actor),
                      if (_detail!.lang.isNotEmpty)
                        _metaLine('语言', _detail!.lang),
                      if (_detail!.duration.isNotEmpty)
                        _metaLine('片长', _detail!.duration),
                    ],
                    SizedBox(height: w * 0.08),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _epButton(int i, String name) {
    final bool resume = _resume != null &&
        _detail != null &&
        _detail!.sources[_sourceIndex].episodes[i].url == _resume!.url;
    return GestureDetector(
      onTap: () => _play(_sourceIndex, i),
      child: Container(
        constraints: const BoxConstraints(minWidth: 62),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: resume ? kAccent.withOpacity(0.22) : Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: resume ? kAccent.withOpacity(0.6) : Colors.white.withOpacity(0.06),
          ),
        ),
        child: Text(
          name,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            color: resume ? Colors.white : Colors.white70,
          ),
        ),
      ),
    );
  }

  Widget _badge(String text, {Color? color}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
        decoration: BoxDecoration(
          color: (color ?? Colors.white).withOpacity(0.12),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 10,
            color: color ?? Colors.white70,
          ),
        ),
      );

  Widget _metaLine(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 42,
              child: Text(k,
                  style: const TextStyle(fontSize: 11.5, color: Colors.white30)),
            ),
            Expanded(
              child: Text(v,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: Colors.white54)),
            ),
          ],
        ),
      );
}
