import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/models.dart';
import '../core/storage.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'detail_page.dart';

/// 收藏页
class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  List<Vod> _list = <Vod>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await Store.favorites();
    if (!mounted) return;
    setState(() {
      _list = list;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('我的收藏')),
      body: _loading
          ? const LoadingView()
          : (_list.isEmpty
              ? const EmptyView(text: '还没有收藏，去首页逛逛吧')
              : RefreshIndicator(
                  onRefresh: _load,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: <Widget>[
                      vodSliverGrid(
                        _list,
                        onTap: (Vod v) async {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => DetailPage(
                                      vod: v,
                                      siteIndex:
                                          AppState.i.indexOfApi(v.siteApi),
                                    )),
                          );
                          _load();
                        },
                      ),
                    ],
                  ),
                )),
    );
  }
}

/// 观看历史
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<HistoryEntry> _list = <HistoryEntry>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await Store.history();
    if (!mounted) return;
    setState(() {
      _list = list;
      _loading = false;
    });
  }

  String _progress(HistoryEntry e) {
    final int s = e.position;
    if (s <= 0) return e.episode;
    final int m = s ~/ 60;
    return '${e.episode} · 看到 ${m > 0 ? "$m 分" : "$s 秒"}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('观看历史'),
        actions: <Widget>[
          if (_list.isNotEmpty)
            TextButton(
              onPressed: () async {
                await Store.clearHistory();
                _load();
              },
              child: const Text('清空',
                  style: TextStyle(fontSize: 13, color: Colors.white54)),
            ),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : (_list.isEmpty
              ? const EmptyView(text: '还没有观看记录')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                  itemCount: _list.length,
                  separatorBuilder: (_, __) => const Divider(height: 18),
                  itemBuilder: (BuildContext ctx, int i) {
                    final HistoryEntry e = _list[i];
                    return InkWell(
                      onTap: () async {
                        await Navigator.of(ctx).push(
                          MaterialPageRoute<void>(
                            builder: (_) => DetailPage(
                              vod: Vod(
                                id: e.id,
                                name: e.name,
                                pic: e.pic,
                                remarks: e.episode,
                                typeName: '',
                                year: '',
                                area: '',
                                score: '',
                                updated: '',
                                siteApi: e.siteApi,
                              ),
                              siteIndex: AppState.i.indexOfApi(e.siteApi),
                            ),
                          ),
                        );
                        _load();
                      },
                      onLongPress: () async {
                        await Store.removeHistory(e.id);
                        _load();
                      },
                      child: Row(
                        children: <Widget>[
                          SizedBox(
                            width: 78,
                            height: 104,
                            child: VodPic(url: e.pic, radius: 8),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  e.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: <Widget>[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: kAccent.withOpacity(0.18),
                                        borderRadius:
                                            BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        _progress(e),
                                        style: const TextStyle(
                                            fontSize: 10, color: kAccent),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.play_circle_outline,
                              color: Colors.white24, size: 22),
                        ],
                      ),
                    );
                  },
                )),
    );
  }
}
