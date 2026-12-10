import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'detail_page.dart';

/// 通用列表页：指定资源站 + 分类 / 关键词分页加载
class ListPage extends StatefulWidget {
  const ListPage({
    super.key,
    required this.title,
    this.typeId,
    this.keyword,
    this.siteIndex = 0,
  });

  final String title;
  final int? typeId;
  final String? keyword;
  final int siteIndex;

  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> {
  final List<Vod> _items = <Vod>[];
  final ScrollController _sc = ScrollController();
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
    if (_sc.position.pixels >= _sc.position.maxScrollExtent - 420) {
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
      final res = await _api.fetchPage(
        typeId: widget.typeId,
        keyword: widget.keyword,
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
        typeId: widget.typeId,
        keyword: widget.keyword,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: RefreshIndicator(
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
              const SliverToBoxAdapter(child: EmptyView(text: '暂无内容'))
            else
              vodSliverGrid(
                _items,
                onTap: (Vod v) => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        DetailPage(vod: v, siteIndex: widget.siteIndex),
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 26, top: 8),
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
    );
  }
}
