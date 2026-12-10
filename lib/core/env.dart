/// ============================================================
///  唯一需要你手动修改的地方
/// ============================================================
///  1) 注册 GitHub 账号，建一个 public 仓库（例如 weimi-tv）
///  2) 把 tank999999999 改成你的用户名，weimi-tv 改成仓库名
///  3) 仓库里放 config/config.json（本工程已附带一份，直接上传即可）
///  4) 以后想换接口 / 改公告 / 推更新，只需要改 GitHub 上的 config.json，
///     所有已安装的 APP 下次启动自动生效，不用重新打包。
///
///  注意：仓库必须是 public，否则 raw 链接需要 token，APP 拉不到。
class Env {
  /// ↓↓↓ 改这里 ↓↓↓
  static const String ghUser = 'tank9999999999';
  static const String ghRepo = 'weimi-tv';
  static const String ghBranch = 'main';

  /// 配置文件在仓库里的路径
  static const String configPath = 'config/config.json';

  /// 当前 APP 版本（改了要跟 pubspec.yaml 的 version 保持一致）
  static const String appVersion = '1.0.0';
  static const int versionCode = 1;

  static String get rawPrimary =>
      'https://raw.githubusercontent.com/$ghUser/$ghRepo/$ghBranch/$configPath';

  /// 配置拉取地址池：国内直连 raw.githubusercontent.com 经常超时，
  /// 这里按顺序尝试，任意一个成功就用。改 GitHub 上的 config.json 即刻生效。
  static List<String> get configUrls => <String>[
        'https://cdn.jsdelivr.net/gh/$ghUser/$ghRepo@$ghBranch/$configPath',
        'https://raw.gitmirror.com/$ghUser/$ghRepo/$ghBranch/$configPath',
        'https://ghproxy.net/https://raw.githubusercontent.com/$ghUser/$ghRepo/$ghBranch/$configPath',
        rawPrimary,
      ];

  /// 全局默认 UA（部分资源站的 m3u8 做了 UA 校验）
  static const String ua =
      'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';
}
