import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'detail_page.dart';

/// 搜索：两个资源站一起搜，结果交替排列
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _tec = TextEditingController();
  final FocusNode _fn = FocusNode();
  final List<Vod> _result = <Vod>[];
  final List<int> _siteOf = <int>[];
  bool _loading = false;
  bool _searched = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fn.requestFocus());
  }

  @override
  void dispose() {
    _tec.dispose();
    _fn.dispose();
    super.dispose();
  }

  Future<void> _search(String kw) async {
    final String key = kw.trim();
    if (key.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
      _searched = true;
    });

    final int n = AppState.i.siteCount;
    final futures = <Future<VodPage>>[
      for (int i = 0; i < n; i++)
        AppState.i
            .apiOf(i)
            .fetchPage(keyword: key, page: 1, limit: 30)
            .catchError((Object _) => VodPage.empty),
    ];
    final pages = await Future.wait(futures);
    if (!mounted) return;

    final out = <Vod>[];
    final outSite = <int>[];
    int maxLen = 0;
    for (final p in pages) {
      if (p.list.length > maxLen) maxLen = p.list.length;
    }
    for (int k = 0; k < maxLen; k++) {
      for (int i = 0; i < pages.length; i++) {
        if (k < pages[i].list.length) {
          out.add(pages[i].list[k]);
          outSite.add(i);
        }
      }
    }

    setState(() {
      _result
        ..clear()
        ..addAll(out);
      _siteOf
        ..clear()
        ..addAll(outSite);
      _loading = false;
    });
  }

  void _open(int i) {
    if (i < 0 || i >= _result.length) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            DetailPage(vod: _result[i], siteIndex: _siteOf[i]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hot = AppState.i.hotKeywords;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _tec,
          focusNode: _fn,
          textInputAction: TextInputAction.search,
          onSubmitted: _search,
          style: const TextStyle(fontSize: 14, color: Colors.white),
          decoration: InputDecoration(
            hintText: '输入片名 / 关键词 / 番号',
            hintStyle: const TextStyle(fontSize: 13, color: Colors.white30),
            filled: true,
            fillColor: Colors.white.withOpacity(0.06),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: BorderSide.none,
            ),
            isDense: true,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => _search(_tec.text),
            child: const Text('搜索',
                style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      body: _loading
          ? const LoadingView(text: '两个资源站一起搜索…')
          : (_result.isEmpty
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  children: <Widget>[
                    Text(
                      _searched ? '两个站都没搜到，换个关键词试试' : '热门搜索',
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 9,
                      runSpacing: 9,
                      children: <Widget>[
                        for (final k in hot)
                          ActionChip(
                            label: Text(k),
                            onPressed: () {
                              _tec.text = k;
                              _search(k);
                            },
                            backgroundColor: kCard,
                            side: BorderSide(
                                color: Colors.white.withOpacity(0.07)),
                          ),
                      ],
                    ),
                  ],
                )
              : CustomScrollView(
                  slivers: <Widget>[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                        child: Text(
                          '共 ${_result.length} 个结果（两个站合并）',
                          style: const TextStyle(
                              fontSize: 12, color: Colors.white38),
                        ),
                      ),
                    ),
                    vodSliverGrid(
                      _result,
                      onTap: (Vod _) {},
                      onTapIndex: _open,
                    ),
                  ],
                )),
    );
  }
}
