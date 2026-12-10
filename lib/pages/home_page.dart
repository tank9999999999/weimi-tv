import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/env.dart';
import '../core/models.dart';
import '../core/storage.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'detail_page.dart';
import 'favorites_page.dart';
import 'search_page.dart';
import 'settings_page.dart';

/// 底部导航：首页 / 收藏 / 我的
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  int _favEpoch = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const HomePage(),
      FavoritesPage(key: ValueKey<int>(_favEpoch)),
      const MinePage(),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (int i) => setState(() {
          _index = i;
          if (i == 1) _favEpoch++;
        }),
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label: '首页',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.favorite_border),
            activeIcon: Icon(Icons.favorite),
            label: '收藏',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: '我的',
          ),
        ],
      ),
    );
  }
}

/// 首页：顶部 首页 / 如意资源 / 维秘资源 三栏
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final sites = AppState.i.config.sites;
    final int tabCount = 1 + (sites.isEmpty ? 0 : sites.length);
    final List<Widget> tabs = <Widget>[
      const Tab(text: '首页'),
      for (final SiteConfig s in sites) Tab(text: s.name),
    ];
    final List<Widget> views = <Widget>[
      const LatestFeed(),
      for (int i = 0; i < sites.length; i++) SiteFeed(siteIndex: i),
    ];

    return DefaultTabController(
      key: ValueKey<int>(tabCount),
      length: tabCount,
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppState.i.config.appName),
          actions: <Widget>[
            IconButton(
              tooltip: '搜索',
              icon: const Icon(Icons.search_rounded),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SearchPage()),
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(42),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                padding: const EdgeInsets.only(left: 8),
                indicatorSize: TabBarIndicatorSize.label,
                indicatorColor: kAccent,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white54,
                labelStyle:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                unselectedLabelStyle: const TextStyle(fontSize: 14),
                tabs: tabs,
              ),
            ),
          ),
        ),
        body: TabBarView(children: views),
      ),
    );
  }
}

/// 首页栏：两个资源站最新内容混合推荐
class LatestFeed extends StatefulWidget {
  const LatestFeed({super.key});

  @override
  State<LatestFeed> createState() => _LatestFeedState();
}

class _FeedItem {
  const _FeedItem(this.vod, this.site);
  final Vod vod;
  final int site;
}

class _LatestFeedState extends State<LatestFeed> {
  final List<_FeedItem> _items = <_FeedItem>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<Vod>> _one(int index) async {
    try {
      final VodPage p =
          await AppState.i.apiOf(index).fetchPage(page: 1, limit: 20);
      return p.list;
    } catch (_) {
      return <Vod>[];
    }
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final int n = AppState.i.siteCount;
    final lists = await Future.wait(<Future<List<Vod>>>[
      for (int i = 0; i < n; i++) _one(i),
    ]);
    if (!mounted) return;

    final merged = <_FeedItem>[];
    int maxLen = 0;
    for (final l in lists) {
      if (l.length > maxLen) maxLen = l.length;
    }
    for (int k = 0; k < maxLen; k++) {
      for (int i = 0; i < lists.length; i++) {
        if (k < lists[i].length) merged.add(_FeedItem(lists[i][k], i));
      }
    }

    setState(() {
      _items
        ..clear()
        ..addAll(merged);
      _loading = false;
      _error = merged.isEmpty ? '两个资源站都没有返回数据，检查一下网络' : null;
    });
  }

  void _open(int index) {
    if (index < 0 || index >= _items.length) return;
    final _FeedItem it = _items[index];
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailPage(vod: it.vod, siteIndex: it.site),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notice = AppState.i.config.notice;
    final vods = <Vod>[for (final e in _items) e.vod];

    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          if (notice.trim().isNotEmpty)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: kAccent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: kAccent.withOpacity(0.25)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(Icons.campaign_outlined, size: 16, color: kAccent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        notice,
                        style: const TextStyle(
                            fontSize: 12, color: Colors.white70, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(14, 8, 14, 0),
              child: Row(
                children: <Widget>[
                  Text(
                    '最新推荐',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white),
                  ),
                  Spacer(),
                  Text('下拉刷新',
                      style: TextStyle(fontSize: 11, color: Colors.white24)),
                ],
              ),
            ),
          ),
          if (_loading)
            const SliverToBoxAdapter(child: LoadingView(text: '正在聚合两个资源站…'))
          else if (_error != null)
            SliverToBoxAdapter(child: ErrorView(message: _error!, onRetry: _load))
          else if (vods.isEmpty)
            const SliverToBoxAdapter(child: EmptyView(text: '暂无内容'))
          else
            vodSliverGrid(vods, onTap: (Vod _) {}, onTapIndex: _open),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 28),
              child: Center(
                child: Text(
                  _loading ? '' : '想看分类就切到上面两个资源站',
                  style: const TextStyle(fontSize: 11, color: Colors.white24),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 单个资源站：顶部二级分类 + 内容列表
class SiteFeed extends StatefulWidget {
  const SiteFeed({super.key, required this.siteIndex});

  final int siteIndex;

  @override
  State<SiteFeed> createState() => _SiteFeedState();
}

class _SiteFeedState extends State<SiteFeed> {
  final List<Vod> _items = <Vod>[];
  final ScrollController _sc = ScrollController();
  List<VodClass> _cats = <VodClass>[];
  int _typeId = 0;
  bool _loading = false;
  bool _first = true;
  String? _error;
  int _page = 1;
  int _pageCount = 1;

  ApiClient get _api => AppState.i.apiOf(widget.siteIndex);

  @override
  void initState() {
    super.initState();
    _sc.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCats();
      _reload();
    });
  }

  @override
  void dispose() {
    _sc.removeListener(_onScroll);
    _sc.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_sc.hasClients) return;
    if (_sc.position.pixels >= _sc.position.maxScrollExtent - 420) {
      _loadMore();
    }
  }

  Future<void> _loadCats() async {
    try {
      final all = await _api.fetchClasses();
      final subs = all.where((VodClass c) => c.pid != 0).toList();
      if (!mounted) return;
      setState(() => _cats = subs.isEmpty ? all : subs);
    } catch (_) {
      // 分类拿不到不影响列表
    }
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
      _page = 1;
    });
    try {
      final res = await _api.fetchPage(
        typeId: _typeId > 0 ? _typeId : null,
        page: 1,
        limit: 24,
      );
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(res.list);
        _pageCount = res.pageCount <= 0 ? 1 : res.pageCount;
        _page = 1;
        _first = false;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
        _first = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
        _first = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _page >= _pageCount) return;
    setState(() => _loading = true);
    try {
      final int next = _page + 1;
      final res = await _api.fetchPage(
        typeId: _typeId > 0 ? _typeId : null,
        page: next,
        limit: 24,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(res.list);
        _page = next;
        _pageCount = res.pageCount <= 0 ? _pageCount : res.pageCount;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  void _open(Vod v) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailPage(vod: v, siteIndex: widget.siteIndex),
      ),
    );
  }

  Widget _catBar() {
    final int count = _cats.length + 1;
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 7, 12, 7),
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (BuildContext ctx, int i) {
          final bool isAll = i == 0;
          final int id = isAll ? 0 : _cats[i - 1].id;
          final String label = isAll ? '全部' : _cats[i - 1].name;
          final bool sel = id == _typeId;
          return GestureDetector(
            onTap: () {
              if (_typeId == id) return;
              setState(() => _typeId = id);
              _reload();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: sel ? kAccent : Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: sel ? kAccent : Colors.white.withOpacity(0.07),
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  color: sel ? Colors.white : Colors.white60,
                  fontWeight: sel ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        _catBar(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _reload,
            child: CustomScrollView(
              controller: _sc,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: <Widget>[
                if (_first && _loading)
                  const SliverToBoxAdapter(child: LoadingView())
                else if (_error != null && _items.isEmpty)
                  SliverToBoxAdapter(
                      child: ErrorView(message: _error!, onRetry: _reload))
                else if (_items.isEmpty)
                  const SliverToBoxAdapter(child: EmptyView(text: '这个分类暂无内容'))
                else
                  vodSliverGrid(_items, onTap: _open),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 26),
                    child: Center(
                      child: _loading && !_first
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              _page >= _pageCount
                                  ? '共 ${_items.length} 条 · 已到底'
                                  : '',
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.white24),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 我的
class MinePage extends StatefulWidget {
  const MinePage({super.key});

  @override
  State<MinePage> createState() => _MinePageState();
}

class _MinePageState extends State<MinePage> {
  int _favCount = 0;
  int _hisCount = 0;

  @override
  void initState() {
    super.initState();
    _count();
  }

  Future<void> _count() async {
    final f = await Store.favorites();
    final h = await Store.history();
    if (!mounted) return;
    setState(() {
      _favCount = f.length;
      _hisCount = h.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('我的')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 30),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[Color(0xFF2A2450), Color(0xFF1A1B24)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: kAccent.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.play_circle_fill_rounded,
                      color: Colors.white, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        AppState.i.config.appName,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${AppState.i.siteCount} 个资源站 · ${AppState.i.configStatus}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11.5, color: Colors.white54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: _statCard(
                    '收藏', '$_favCount', Icons.favorite_border, _openFavorites),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _statCard(
                    '历史', '$_hisCount', Icons.history_rounded, _openHistory),
              ),
            ],
          ),
          const SizedBox(height: 22),
          _tile(Icons.tune_rounded, '设置与更新', '检查更新 · 清除记录', _openSettings),
          _tile(Icons.info_outline, '关于', 'v${Env.appVersion}', _about),
        ],
      ),
    );
  }

  Future<void> _openFavorites() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const FavoritesPage()),
    );
    if (mounted) _count();
  }

  Future<void> _openHistory() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const HistoryPage()),
    );
    if (mounted) _count();
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
    );
    if (mounted) setState(() {});
  }

  Widget _statCard(
      String label, String value, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: kCard,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: <Widget>[
            Icon(icon, size: 20, color: kAccent),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Colors.white),
            ),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(fontSize: 11.5, color: Colors.white54)),
          ],
        ),
      ),
    );
  }

  Widget _tile(
      IconData icon, String title, String subtitle, VoidCallback onTap) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, size: 22, color: Colors.white70),
      title:
          Text(title, style: const TextStyle(fontSize: 14, color: Colors.white)),
      subtitle: Text(subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5, color: Colors.white38)),
      trailing: const Icon(Icons.chevron_right, color: Colors.white24, size: 20),
      onTap: onTap,
    );
  }

  void _about() {
    showAboutDialog(
      context: context,
      applicationName: AppState.i.config.appName,
      applicationVersion: 'v${Env.appVersion}',
      applicationLegalese:
          '苹果CMS V10 接口聚合客户端\n${AppState.i.siteCount} 个资源站 · 配置远程热更新',
    );
  }
}
