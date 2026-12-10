import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/env.dart';
import '../core/models.dart';
import '../core/storage.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'category_page.dart';
import 'detail_page.dart';
import 'favorites_page.dart';
import 'search_page.dart';
import 'settings_page.dart';

/// 底部导航壳子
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
      const CategoryPage(),
      FavoritesPage(key: ValueKey<int>(_favEpoch)),
      const MinePage(),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (int i) => setState(() {
          _index = i;
          if (i == 2) _favEpoch++;
        }),
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label: '首页',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.grid_view_outlined),
            activeIcon: Icon(Icons.grid_view_rounded),
            label: '分类',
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

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<Vod> _items = <Vod>[];
  final ScrollController _sc = ScrollController();
  bool _loading = false;
  bool _first = true;
  String? _error;
  int _page = 1;
  int _pageCount = 1;

  @override
  void initState() {
    super.initState();
    _sc.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  @override
  void dispose() {
    _sc.removeListener(_onScroll);
    _sc.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_sc.hasClients) return;
    if (_sc.position.pixels >= _sc.position.maxScrollExtent - 480) {
      _loadMore();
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
      final res = await AppState.i.api.fetchPage(page: 1, limit: 24);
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
    if (_loading) return;
    if (_page >= _pageCount) return;
    setState(() => _loading = true);
    try {
      final int next = _page + 1;
      final res = await AppState.i.api.fetchPage(page: next, limit: 24);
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

  void _openDetail(Vod v) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => DetailPage(vod: v)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String notice = AppState.i.config.notice;
    return Scaffold(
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
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ConfigRepository.instance.refresh();
          if (mounted) setState(() {});
          await _reload();
        },
        child: CustomScrollView(
          controller: _sc,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            if (notice.trim().isNotEmpty)
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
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
                      const Icon(Icons.campaign_outlined,
                          size: 16, color: kAccent),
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
                padding: EdgeInsets.fromLTRB(14, 6, 14, 0),
                child: Row(
                  children: <Widget>[
                    Text(
                      '最近更新',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white),
                    ),
                    Spacer(),
                    Text(
                      '下拉可刷新配置',
                      style: TextStyle(fontSize: 11, color: Colors.white24),
                    ),
                  ],
                ),
              ),
            ),
            if (_first && _loading)
              const SliverToBoxAdapter(child: LoadingView())
            else if (_error != null && _items.isEmpty)
              SliverToBoxAdapter(
                  child: ErrorView(message: _error!, onRetry: _reload))
            else if (_items.isEmpty)
              const SliverToBoxAdapter(child: EmptyView(text: '暂无内容'))
            else
              vodSliverGrid(_items, onTap: _openDetail),
            SliverToBoxAdapter(
              child: _loading && !_first
                  ? const LoadingView(text: '加载更多…')
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 24, top: 6),
                      child: Center(
                        child: Text(
                          _page >= _pageCount
                              ? '— 已经到底了 · 线路 ${AppState.i.site.name} —'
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
    );
  }
}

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
                        '线路：${AppState.i.site.name} · ${AppState.i.configStatus}',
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
                child: _statCard('收藏', '$_favCount', Icons.favorite_border,
                    _openFavorites),
              ),
              const SizedBox(width: 12),
              Expanded(
                child:
                    _statCard('历史', '$_hisCount', Icons.history_rounded, _openHistory),
              ),
            ],
          ),
          const SizedBox(height: 22),
          _tile(Icons.swap_horiz_rounded, '资源线路', AppState.i.site.name, _pickSite),
          _tile(Icons.tune_rounded, '设置与更新', '远程配置 · 检查更新', _openSettings),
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

  Widget _tile(IconData icon, String title, String subtitle, VoidCallback onTap) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, size: 22, color: Colors.white70),
      title: Text(title,
          style: const TextStyle(fontSize: 14, color: Colors.white)),
      subtitle: Text(subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5, color: Colors.white38)),
      trailing: const Icon(Icons.chevron_right, color: Colors.white24, size: 20),
      onTap: onTap,
    );
  }

  Future<void> _pickSite() async {
    final sites = AppState.i.config.sites;
    final int? picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0xFF15171E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('选择资源线路',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
              ),
            ),
            for (int i = 0; i < sites.length; i++)
              ListTile(
                title: Text(sites[i].name,
                    style: const TextStyle(fontSize: 14, color: Colors.white)),
                subtitle: Text(sites[i].api,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(fontSize: 10.5, color: Colors.white30)),
                trailing: i == AppState.i.siteIndex
                    ? const Icon(Icons.check_circle, color: kAccent)
                    : null,
                onTap: () => Navigator.of(ctx).pop(i),
              ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
    if (picked != null) {
      AppState.i.setSite(picked);
      await ConfigRepository.instance.saveSiteIndex(picked);
      if (mounted) setState(() {});
    }
  }

  void _about() {
    showAboutDialog(
      context: context,
      applicationName: AppState.i.config.appName,
      applicationVersion: 'v${Env.appVersion}',
      applicationLegalese: '基于苹果CMS V10 JSON 接口\n配置远程热更新 · Flutter',
    );
  }
}
