# 影视聚合 · Flutter 影视 APP（多资源站 / 苹果CMS V10 / 零服务器 / GitHub 全托管）

一个可以直接用的影视 APP 壳子：接口、公告、资源站、更新提示**全部由 GitHub 上的一个 JSON 控制**，改 JSON 就等于改 APP，不用重新打包、不用发版、不用服务器。

- **多资源站聚合**：如意资源（`xyezy.com`）+ 维秘资源（`api.weimi11.xyz`），首页顶部三栏切换，各自带二级分类
- 接口：苹果CMS V10 标准 JSON 接口（`ac=list` / `ac=detail`）
- 打包：GitHub Actions 免费编译 APK，push 代码自动出包，打到 tag 自动发 Release
- 热更：APP 启动时从 GitHub raw（含 3 个国内镜像）拉配置，失败自动回退到本地缓存 → 内置兜底
- 播放：`video_player`（ExoPlayer）原生 HLS，显式 `formatHint` + 25s 超时 + 断点续播 + 倍速 + 全屏；已关闭 Impeller 规避黑屏

---

## 一、整体架构（先看懂这个）

```
GitHub 仓库
├── lib/ ................ Flutter 源码（APP 本体）
├── config/config.json .. 【热更核心】接口/公告/线路/更新，全在这里
├── .github/workflows ... push 即自动编译 APK
└── tools/ .............. 打包补丁 + 一键改用户名脚本

APP 启动
  ├─ 读本地缓存配置（秒开）
  ├─ 后台拉 GitHub config.json（3 个镜像依次试）
  │    ├─ 成功 → 覆盖缓存 → 立即生效
  │    └─ 失败 → 继续用缓存 / 内置兜底配置（APP 照常能用）
  └─ 所有请求走 config.json 里的 sites[].api
```

**为什么要这么设计**：你换接口、换域名、加线路、改公告，只要在 GitHub 网页上改几行 JSON 并 Commit，所有已安装的 APP 下次启动就生效——这才是「没有服务器也能远程更新」的正确姿势。

---

## 二、5 分钟上线（不需要在本机装任何东西）

### 1. 建仓库

1. 注册/登录 GitHub
2. New repository → 名字随意（例如 `weimi-tv`）→ **必须选 Public** → Create
3. 把本项目**所有文件**上传上去（网页上点 `Add file → Upload files`，直接把整个文件夹拖进去，注意 `.github` 目录也要传）

### 2. 把你的用户名填进去（二选一）

**方式 A：网页手改（推荐，不用装环境）**

打开仓库里 `lib/core/env.dart`，点右上角铅笔编辑：

```dart
static const String ghUser = 'GH_USER';   // ← 改成你的 GitHub 用户名
static const String ghRepo = 'GH_REPO';   // ← 改成你的仓库名
```

再打开 `config/config.json`，把最后一行的 `GH_USER` / `GH_REPO` 也换成你的（用于"检查更新"跳转 Release）。

**方式 B：本机一键脚本（Windows）**

```powershell
powershell -ExecutionPolicy Bypass -File tools\setup.ps1 -GhUser 你的用户名 -GhRepo 仓库名
```

### 3. 等它自动打包

push 之后进仓库 **Actions** 页：

- `Build APK` 这个 workflow 会自动跑（约 5~8 分钟，首次编译要下载 Flutter SDK，慢一点）
- 跑完后点进这次运行 → 页面底部 **Artifacts** → 下载 `weimi-tv-apk`
- 解压得到 `weimi-tv.apk`，传到手机安装（需允许"未知来源"）

> 想让它出现在 Release 里方便分享：在仓库里 `Releases → Draft a new release`，Tag 填 `v1.0.0` 发布即可；也可以在本地 `git tag v1.0.0 && git push --tags`，workflow 会自动把 APK 挂到 Release。

### 4. 验证

打开 APP → 首页应出现「最近更新」的影片网格。如果没有：

- 进「我的 → 设置与更新 → 立即从 GitHub 拉取最新配置」
- 还是不行，看「我的」页顶部显示的线路名和配置状态，确认 `config.json` 里的 `sites[].api` 写得对不对

---

## 三、日常运营：改 GitHub 就等于改 APP

打开仓库 `config/config.json` 直接编辑，Commit 后**所有用户下次打开 APP 自动生效**。

### 加一条新资源站（接口挂了就靠这个救）

```json
"sites": [
  {
    "name": "如意资源",
    "api": "https://xyezy.com/api.php/provide/vod/",
    "headers": {},
    "play_headers": {},
    "enabled": true
  },
  {
    "name": "维秘资源",
    "api": "https://api.weimi11.xyz/api.php/provide/vod/",
    "headers": {},
    "play_headers": {},
    "enabled": true
  }
]
```

- `api` 填苹果CMS接口根地址即可，`?ac=list` 之类参数不用写，APP 自己拼
- `name` 直接决定首页顶部那一栏的标题，加一条就多一栏
- `enabled: false` 临时下架（不用删）
- `headers` 只作用于接口请求；`play_headers` 只作用于播放请求（默认都不带 Referer，避免被 CDN 判为盗链）

### 改公告

```json
"notice": "今晚 0 点维护，请切换备用线路"
```

首页顶部会立刻出现这条横幅。

### 推版本更新（提示用户下载新 APK）

```json
"update": {
  "version_code": 2,
  "version_name": "1.0.1",
  "apk_url": "https://github.com/你的用户名/仓库名/releases/download/v1.0.1/weimi-tv.apk",
  "force": false,
  "changelog": "1. 修复播放卡顿\n2. 新增线路"
}
```

- `version_code` 必须大于 APP 里的 `Env.versionCode`（同时改 `pubspec.yaml` 的 `1.0.1+2`）
- 用户在「我的 → 设置与更新 → 检查更新」能看到，并一键复制下载地址

### 播放 403 / 花屏 / 卡顿（防盗链）

有部分资源站的 m3u8 会校验 `Referer` / `User-Agent`。在对应线路里加：

```json
"headers": {
  "Referer": "https://播放源域名/",
  "User-Agent": "Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/120 Mobile Safari/537.36"
}
```

这个 headers 同时作用于接口请求和视频播放请求（代码里已注入 `video_player`）。

---

## 四、接口说明（你给的那几个都能用）

| 用途 | 地址 |
|---|---|
| JSON 列表/搜索 | `https://api.weimi11.xyz/api.php/provide/vod/?ac=list` |
| JSON 详情 | `https://api.weimi11.xyz/api.php/provide/vod/?ac=detail&ids=3432` |
| 通用 XML | `https://api.weimi11.xyz/api.php/provide/vod/at/xml/` |
| 海洋CMS 专用 XML | `https://api.weimi11.xyz/api.php/provide/vod/at/xmlsea/` |

**本 APP 走 JSON 接口**，原因很实在：

- `ac=list` 只返回 id/名称/分类，**没有封面**，做不出好看的列表
- `ac=detail` 才带 `vod_pic`、`vod_play_url`、`vod_score`、简介等全套字段
- XML 接口字段更少、还得额外解析，功能上不如 JSON 划算

APP 实际使用的参数：

```
列表：  ?ac=detail&pg=1&limit=24&t=分类ID
搜索：  ?ac=detail&wd=关键词&pg=1&limit=40
详情：  ?ac=detail&ids=影片ID
```

代码里的解析逻辑（`lib/core/models.dart`）：

- `vod_play_from` 按 `$$$` 拆 = 多条线路
- `vod_play_url` 按 `$$$` 拆 = 每条线路的集数串，再按 `#` 拆集，集内 `名称$地址`
- 只保留 `http(s)` 直链，需要"解析器"的地址自动跳过

换成任何一家标准苹果CMS站，只改 `config.json` 里的 `api` 就行，代码零改动（分类也是从接口的 `class` 字段自动生成的）。

---

## 五、目录结构

```
weimi-tv/
├── lib/
│   ├── main.dart                 入口 + 启动时拉远程配置
│   ├── core/
│   │   ├── env.dart              ★ 唯一要改的地方（GitHub 用户名/仓库）
│   │   ├── api_client.dart       苹果CMS JSON 接口封装
│   │   ├── models.dart           Vod / 详情 / 线路 / 分集 解析
│   │   ├── config.dart           远程配置模型 + 拉取 + 缓存 + 全局状态
│   │   ├── storage.dart          收藏 / 历史 / 倍速 本地存储
│   │   └── theme.dart            暗色主题
│   ├── pages/
│   │   ├── home_page.dart        顶部三栏（首页混合/如意/维秘）+ 二级分类 + 底部导航 + 我的
│   │   ├── category_page.dart    独立分类页（已并入首页，保留备用）
│   │   ├── list_page.dart        指定资源站的分类列表 / 分页
│   │   ├── search_page.dart      两个站合并搜索
│   │   ├── detail_page.dart      详情 + 选集 + 收藏
│   │   ├── player_page.dart      播放器（HLS 识别/超时提示/倍速/全屏/续播）
│   │   ├── favorites_page.dart   收藏 + 历史
│   │   └── settings_page.dart    检查更新 / 清除记录
│   └── widgets/common.dart       封面卡片 / 网格 / 状态视图
├── config/config.json            ★ 热更配置文件
├── .github/workflows/build-apk.yml
├── tools/
│   ├── patch_android.py          CI 里给生成的 Android 工程打补丁
│   └── setup.ps1                 一键替换 GitHub 用户名的脚本
└── pubspec.yaml
```

---

## 六、本地构建（可选，不想用 Actions 时）

本机需要：Flutter 3.24+（自带 Dart）、Android SDK、Java 17。

```bash
# 1. 生成 android 工程（只需一次）
flutter create --platforms=android --org com.weimi --project-name weimi_tv _shell
cp -r _shell/android ./android
python tools/patch_android.py
rm -rf _shell

# 2. 拉依赖 + 出包
flutter pub get
flutter build apk --release
# 产物：build/app/outputs/flutter-apk/app-release.apk
```

装完 Flutter 后建议先 `flutter doctor` 确认 Android toolchain 打勾。

**换桌面图标**：准备一张 1024×1024 的 PNG，放 `assets/icon/icon.png`，然后

```bash
flutter pub add --dev flutter_launcher_icons
flutter pub add flutter_launcher_icons
# 在 pubspec.yaml 末尾加：
# flutter_launcher_icons:
#   android: true
#   image_path: "assets/icon/icon.png"
#   adaptive_icon_background: "#0E0F13"
dart run flutter_launcher_icons
```

## 七、常见问题

**Q：为什么仓库里没有 `android/` 目录？**
故意的。手写 Android 工程容易因为 gradle/AGP 版本对不上导致打包失败，所以 CI 里用 `flutter create --platforms=android` 现生成，再用 `tools/patch_android.py` 补上 `INTERNET` 权限（不加的话 release 包完全没网）、中文应用名、`minSdk 23`、版本号。

**Q：Actions 编译失败怎么办？**
看日志最后几行。最常见三类：
1. `pub get` 失败 → 网络抖动，重跑一次
2. gradle 下载超时 → 重跑
3. Dart 编译错误 → 你改代码改坏了，看报错文件行号

**Q：`raw.githubusercontent.com` 打不开，配置拉不到？**
代码里已经内置 3 个镜像依次尝试：`cdn.jsdelivr.net` → `raw.gitmirror.com` → `ghproxy.net` → 官方 raw。任何一个通就行。也可以在 `lib/core/env.dart` 的 `configUrls` 里加你自己的镜像。

**Q：安装时提示"应用未签名/签名冲突"？**
release 包用的是 Flutter 默认 debug 签名（能正常安装）。如果之前装过同包名不同签名的版本，先卸载旧的。

**Q：想上架应用商店？**
那需要正式签名 + 隐私政策 + 内容合规，这个壳子给的是自用/小范围分发的基础版。

**Q：改完代码怎么出包？**
`git push` 到 main 自动出 Artifacts；或者 `git tag v1.0.1 && git push origin v1.0.1` 直接发 Release。

**Q：想加投屏 / 弹幕 / 下载？**
都是在这个结构上加功能：投屏加 `flutter_cast` 之类插件、下载加 `dio` + 本地播放。接口层不用动。

---

## 八、合规提醒

APP 本身不含任何视频文件，只是一个解析并播放第三方采集接口数据的客户端。接口内容、版权、合规责任由接口提供方承担；自用或小范围分发问题不大，公开上架请自行评估当地法规。
