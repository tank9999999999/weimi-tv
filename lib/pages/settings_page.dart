import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/config.dart';
import '../core/env.dart';
import '../core/storage.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// 设置与更新（按需求：去掉「内置配置」和「资源线路」两块）
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _refreshing = false;

  Future<void> _refreshConfig() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final bool ok = await ConfigRepository.instance.refresh();
    if (!mounted) return;
    setState(() => _refreshing = false);
    if (ok) {
      AppState.i.applyConfig(
        ConfigRepository.instance.config,
        status: ConfigRepository.instance.status,
        at: ConfigRepository.instance.fetchedAt,
      );
      if (mounted) toast(context, '配置已更新（${AppState.i.siteCount} 个资源站）');
    } else {
      if (mounted) toast(context, '拉取失败：检查仓库是否 public，或换个网络');
    }
  }

  void _checkUpdate() {
    final UpdateInfo u = AppState.i.config.update;
    if (!u.hasNew) {
      showDialog<void>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          backgroundColor: const Color(0xFF191B22),
          title: const Text('检查更新', style: TextStyle(fontSize: 16)),
          content: Text(
            '当前已是最新版本\n本地 v${Env.appVersion}（${Env.versionCode}）',
            style: const TextStyle(fontSize: 13, color: Colors.white70),
          ),
          actions: <Widget>[
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('好')),
          ],
        ),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: const Color(0xFF191B22),
        title: Text('发现新版本 v${u.versionName}',
            style: const TextStyle(fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              u.changelog.trim().isEmpty ? '建议更新到最新版本。' : u.changelog,
              style: const TextStyle(fontSize: 12.5, color: Colors.white70),
            ),
            const SizedBox(height: 12),
            SelectableText(
              u.apkUrl,
              style: const TextStyle(fontSize: 11, color: kAccent),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: u.apkUrl));
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              if (mounted) toast(context, '下载地址已复制，用浏览器打开安装');
            },
            child: const Text('复制下载地址'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('稍后'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置与更新')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        children: <Widget>[
          _tile(Icons.sync_rounded, '刷新远程配置',
              _refreshing ? '正在从 GitHub 拉取…' : '改完 config.json 后可手动刷一次', _refreshConfig),
          _tile(Icons.system_update_alt_rounded, '检查更新',
              '当前 v${Env.appVersion}', _checkUpdate),
          _tile(Icons.cleaning_services_outlined, '清除观看历史', '只删本地记录', () async {
            await Store.clearHistory();
            if (mounted) toast(context, '观看历史已清除');
          }),
          _tile(Icons.info_outline, '版本信息', 'build ${Env.versionCode}', () {}),
          const SizedBox(height: 26),
          Center(
            child: Text(
              '${AppState.i.siteCount} 个资源站 · ${AppState.i.configStatus}\n'
              '接口数据由第三方采集站提供',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 10.5, height: 1.7, color: Colors.white24),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(
      IconData icon, String title, String subtitle, VoidCallback onTap) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, size: 21, color: Colors.white70),
      title:
          Text(title, style: const TextStyle(fontSize: 13.5, color: Colors.white)),
      subtitle: Text(subtitle,
          style: const TextStyle(fontSize: 11, color: Colors.white30)),
      trailing: const Icon(Icons.chevron_right, color: Colors.white24, size: 20),
      onTap: onTap,
    );
  }
}
