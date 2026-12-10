import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/config.dart';
import '../core/env.dart';
import '../core/storage.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _refreshing = false;

  Future<void> _refreshConfig() async {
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
      toast(context, '配置已更新（${AppState.i.config.sites.length} 条线路）');
    } else {
      toast(context, '配置拉取失败，请检查 GitHub 仓库是否为 public');
    }
    setState(() {});
  }

  void _checkUpdate() {
    final u = AppState.i.config.update;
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
    final sites = AppState.i.config.sites;
    return Scaffold(
      appBar: AppBar(title: const Text('设置与更新')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 30),
        children: <Widget>[
          _section('远程配置'),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: kCard,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      AppState.i.configStatus.startsWith('远程')
                          ? Icons.cloud_done_outlined
                          : Icons.cloud_off_outlined,
                      size: 18,
                      color: AppState.i.configStatus.startsWith('远程')
                          ? kAccent
                          : Colors.white38,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppState.i.configStatus,
                        style: const TextStyle(
                            fontSize: 12.5, color: Colors.white70),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'GitHub：${Env.ghUser}/${Env.ghRepo}@${Env.ghBranch}\n${Env.configPath}',
                  style: const TextStyle(
                      fontSize: 10.5, height: 1.6, color: Colors.white30),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _refreshing ? null : _refreshConfig,
                    icon: _refreshing
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.sync_rounded, size: 17),
                    label: Text(_refreshing ? '正在拉取…' : '立即从 GitHub 拉取最新配置'),
                    style: FilledButton.styleFrom(
                      backgroundColor: kAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _section('资源线路（${sites.length}）'),
          for (int i = 0; i < sites.length; i++)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(sites[i].name,
                  style: const TextStyle(fontSize: 13.5, color: Colors.white)),
              subtitle: Text(
                sites[i].api,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10.5, color: Colors.white30),
              ),
              trailing: i == AppState.i.siteIndex
                  ? const Icon(Icons.check_circle, color: kAccent, size: 20)
                  : const Icon(Icons.radio_button_unchecked,
                      color: Colors.white24, size: 18),
              onTap: () async {
                AppState.i.setSite(i);
                await ConfigRepository.instance.saveSiteIndex(i);
                if (mounted) setState(() {});
              },
            ),
          const SizedBox(height: 20),
          _section('应用'),
          _tile(Icons.system_update_alt_rounded, '检查更新',
              '当前 v${Env.appVersion}', _checkUpdate),
          _tile(Icons.cleaning_services_outlined, '清除观看历史', '', () async {
            await Store.clearHistory();
            if (mounted) toast(context, '观看历史已清除');
          }),
          _tile(Icons.info_outline, '版本信息', 'build ${Env.versionCode}', () {}),
          const SizedBox(height: 24),
          const Center(
            child: Text(
              '接口来自苹果CMS V10 JSON API\n所有配置均可通过 GitHub 远程修改',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10.5, height: 1.7, color: Colors.white24),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Text(
          t,
          style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white38),
        ),
      );

  Widget _tile(IconData icon, String title, String subtitle, VoidCallback onTap) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, size: 21, color: Colors.white70),
      title: Text(title,
          style: const TextStyle(fontSize: 13.5, color: Colors.white)),
      subtitle: subtitle.isEmpty
          ? null
          : Text(subtitle,
              style: const TextStyle(fontSize: 11, color: Colors.white30)),
      trailing: const Icon(Icons.chevron_right, color: Colors.white24, size: 20),
      onTap: onTap,
    );
  }
}
