#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
在 CI 里给 flutter create 现生成的 Android 工程打补丁：

1. 加 INTERNET 权限（release 包默认没有，不加就完全没网络）
2. 允许 http 明文流量（部分采集接口 / 播放源是 http）
3. 改 App 名称（桌面显示中文名）
4. minSdk 提到 23（video_player / ExoPlayer 要求）
5. versionCode / versionName 对齐 pubspec.yaml

用法：python3 tools/patch_android.py
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(".").resolve()
ANDROID = ROOT / "android"
APP_DIR = ANDROID / "app"

APP_LABEL = "影视聚合"
MIN_SDK = 23


def fail(msg: str) -> None:
    print(f"[patch] ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def read_pubspec_version() -> tuple:
    pub = (ROOT / "pubspec.yaml").read_text(encoding="utf-8")
    m = re.search(r"^version:\s*([0-9][0-9.]*)\+(\d+)", pub, re.M)
    if not m:
        print("[patch] pubspec.yaml 没找到 version，使用 1.0.0+1")
        return "1.0.0", "1"
    return m.group(1), m.group(2)


def patch_manifest() -> None:
    man = APP_DIR / "src" / "main" / "AndroidManifest.xml"
    if not man.exists():
        fail(f"找不到 {man}")
    t = man.read_text(encoding="utf-8")

    # 1) INTERNET 权限
    if "android.permission.INTERNET" not in t:
        if "<application" in t:
            t = t.replace(
                "<application",
                '<uses-permission android:name="android.permission.INTERNET"/>\n'
                "    <application",
                1,
            )
        else:
            t = t.replace(
                "</manifest>",
                '    <uses-permission android:name="android.permission.INTERNET"/>\n'
                "</manifest>",
                1,
            )
        print("[patch] 已添加 INTERNET 权限")
    else:
        print("[patch] INTERNET 权限已存在")

    # 2) 明文 http
    if "usesCleartextTraffic" not in t:
        t = re.sub(
            r"<application(\s)",
            '<application android:usesCleartextTraffic="true"\\1',
            t,
            count=1,
        )
        print("[patch] 已开启 usesCleartextTraffic")

    # 3) 应用名
    if re.search(r'android:label="[^"]*"', t):
        t = re.sub(r'android:label="[^"]*"', f'android:label="{APP_LABEL}"', t, count=1)
        print(f"[patch] 应用名 -> {APP_LABEL}")

    # 4) 关闭 Impeller：Flutter 3.24 在 Android 默认开启，
    #    部分机型上会让 video_player 只出声音/黑屏或一直不加载
    if "EnableImpeller" not in t:
        t = re.sub(
            r"(<application[^>]*>)",
            r'\1\n        <meta-data android:name="io.flutter.embedding.android.EnableImpeller" '
            r'android:value="false" />',
            t,
            count=1,
        )
        print("[patch] 已关闭 Impeller（修复视频黑屏 / 卡加载）")

    man.write_text(t, encoding="utf-8")


def patch_gradle() -> None:
    version_name, version_code = read_pubspec_version()
    gradle = APP_DIR / "build.gradle"
    kts = APP_DIR / "build.gradle.kts"

    if gradle.exists():
        t = gradle.read_text(encoding="utf-8")
        t2 = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", f"minSdkVersion {MIN_SDK}", t)
        t2 = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", f"minSdk = {MIN_SDK}", t2)
        t2 = re.sub(r"versionCode\s+flutterVersionCode\.toInteger\(\)", f"versionCode {version_code}", t2)
        t2 = re.sub(r"versionName\s+flutterVersionName", f'versionName "{version_name}"', t2)
        if t2 != t:
            gradle.write_text(t2, encoding="utf-8")
            print(f"[patch] build.gradle: minSdk={MIN_SDK}, version={version_name}+{version_code}")
        else:
            print("[patch] build.gradle 未改动（模板字段可能已变，跳过）")
        return

    if kts.exists():
        t = kts.read_text(encoding="utf-8")
        t2 = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", f"minSdk = {MIN_SDK}", t)
        t2 = re.sub(r'versionCode\s*=\s*flutterVersionCode\.toInt\(\)', f"versionCode = {version_code}", t2)
        t2 = re.sub(r'versionName\s*=\s*flutterVersionName', f'versionName = "{version_name}"', t2)
        if t2 != t:
            kts.write_text(t2, encoding="utf-8")
            print(f"[patch] build.gradle.kts: minSdk={MIN_SDK}")
        return

    fail("既没有 build.gradle 也没有 build.gradle.kts")


def main() -> None:
    if not ANDROID.exists():
        fail("android 目录不存在，先跑 flutter create --platforms=android .shell")
    patch_manifest()
    patch_gradle()
    print("[patch] done")


if __name__ == "__main__":
    main()
