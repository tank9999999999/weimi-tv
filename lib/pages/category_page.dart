import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'list_page.dart';
import 'search_page.dart';

/// 分类页：从接口 class 字段自动生成（换接口自动适配，无需改代码）
class CategoryPage extends StatefulWidget {
  const CategoryPage({super.key});

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  List<VodClass> _classes = <VodClass>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // 关键：只有 ac=list 才返回 class 字段，ac=detail 不带分类
      List<VodClass> classes = await AppState.i.api.fetchClasses();
      if (classes.isEmpty) {
        final res = await AppState.i.api.fetchPage(page: 1, limit: 6);
        classes = res.classes;
      }
      if (!mounted) return;
      setState(() {
        _classes = classes;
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

  /// 组：顶级分类 -> 子分类
  List<MapEntry<VodClass?, List<VodClass>>> _grouped() {
    final byId = <int, VodClass>{for (final c in _classes) c.id: c};
    final roots = <VodClass>[];
    final children = <int, List<VodClass>>{};
    for (final c in _classes) {
      if (c.pid == 0 || !byId.containsKey(c.pid)) {
        roots.add(c);
      } else {
        children.putIfAbsent(c.pid, () => <VodClass>[]).add(c);
      }
    }
    if (roots.isEmpty) {
      // 全是子分类的异常数据：平铺
      return <MapEntry<VodClass?, List<VodClass>>>[
        MapEntry<VodClass?, List<VodClass>>(null, _classes),
      ];
    }
    return roots
        .map((r) => MapEntry<VodClass?, List<VodClass>>(
            r,
            (children[r.id] == null || children[r.id]!.isEmpty)
                ? <VodClass>[r]
                : children[r.id]!))
        .toList();
  }

  void _open(VodClass c) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ListPage(title: c.name, typeId: c.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('分类'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SearchPage()),
            ),
          ),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : (_error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : (_classes.isEmpty
                  ? ErrorView(
                      message: '接口没有返回分类数据\n试试「我的 → 资源线路」切换线路，或点下面重试',
                      onRetry: _load,
                    )
                  : ListView(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 30),
                  children: <Widget>[
                    for (final g in _grouped()) ...<Widget>[
                      if (g.key != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 3,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: kAccent,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                g.key!.name,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      Wrap(
                        spacing: 9,
                        runSpacing: 9,
                        children: <Widget>[
                          for (final c in g.value)
                            InkWell(
                              onTap: () => _open(c),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: (MediaQuery.of(context).size.width -
                                        14 * 2 -
                                        9 * 2) /
                                    3,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                                decoration: BoxDecoration(
                                  color: kCard,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: Colors.white.withOpacity(0.05)),
                                ),
                                child: Column(
                                  children: <Widget>[
                                    Text(
                                      c.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 13, color: Colors.white),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'ID ${c.id}',
                                      style: const TextStyle(
                                          fontSize: 9.5,
                                          color: Colors.white24),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ))),
    );
  }
}
