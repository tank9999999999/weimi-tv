import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/config.dart';
import 'core/theme.dart';
import 'pages/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(
      <DeviceOrientation>[DeviceOrientation.portraitUp]);

  final repo = ConfigRepository.instance;

  // 1) 先读本地缓存（不联网，保证秒开）
  await repo.loadLocal();
  final int idx = await repo.loadSiteIndex();
  AppState.i.applyConfig(repo.config, status: repo.status, at: repo.fetchedAt);
  AppState.i.setSite(idx);

  runApp(const WeimiApp());

  // 2) 再后台从 GitHub 拉最新配置（改 GitHub 即生效）
  final bool ok = await repo.refresh();
  if (ok) {
    AppState.i.applyConfig(repo.config, status: repo.status, at: repo.fetchedAt);
    final int i2 = await repo.loadSiteIndex();
    AppState.i.setSite(i2);
  }
}

class WeimiApp extends StatelessWidget {
  const WeimiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppState.i,
      builder: (BuildContext context, Widget? _) {
        return MaterialApp(
          title: AppState.i.config.appName,
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          // 切换线路时重建整个壳子，让新线路立即生效
          home: MainShell(key: ValueKey<int>(AppState.i.siteIndex)),
          builder: (BuildContext ctx, Widget? child) => MediaQuery(
            data: MediaQuery.of(ctx).copyWith(
              textScaler: TextScaler.noScaling,
            ),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
