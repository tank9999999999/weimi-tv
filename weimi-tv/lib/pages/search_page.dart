import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'detail_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _tec = TextEditingController();
  final FocusNode _fn = FocusNode();
  final List<Vod> _result = <Vod>[];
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
    try {
      final res = await AppState.i.api.fetchPage(keyword: key, page: 1, limit: 40);
      if (!mounted) return;
      setState(() {
        _result
          ..clear()
          ..addAll(res.list);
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
            hintText: '输入片名 / 关键词',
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
          ? const LoadingView(text: '搜索中…')
          : (_error != null
              ? ErrorView(
                  message: _error!,
                  onRetry: () => _search(_tec.text),
                )
              : (_result.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                      children: <Widget>[
                        Text(
                          _searched ? '没有搜到相关影片' : '热门搜索',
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
                              '找到 ${_result.length} 个结果',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.white38),
                            ),
                          ),
                        ),
                        vodSliverGrid(
                          _result,
                          onTap: (Vod v) => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => DetailPage(vod: v)),
                          ),
                        ),
                      ],
                    ))),
    );
  }
}
