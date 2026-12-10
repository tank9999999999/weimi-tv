param(
    [Parameter(Mandatory = $true)][string]$GhUser,
    [Parameter(Mandatory = $true)][string]$GhRepo,
    [string]$Branch = 'main'
)

# 一键把 lib/core/env.dart 和 config/config.json 里的 GH_USER / GH_REPO 换成你自己的
# 用法：  powershell -ExecutionPolicy Bypass -File tools\setup.ps1 -GhUser 你的用户名 -GhRepo 仓库名

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$root = Split-Path -Parent $PSScriptRoot

function Replace-Things($path) {
    if (-not (Test-Path $path)) {
        Write-Host "跳过（不存在）：$path" -ForegroundColor Yellow
        return
    }
    $raw = Get-Content -Path $path -Raw -Encoding UTF8
    $new = $raw.Replace('GH_USER', $GhUser).Replace('GH_REPO', $GhRepo)
    # 文件里已经写成具体用户名时也能改（正则兜底）
    $new = [regex]::Replace($new, "ghUser\s*=\s*'[^']*'", "ghUser = '$GhUser'")
    $new = [regex]::Replace($new, "ghRepo\s*=\s*'[^']*'", "ghRepo = '$GhRepo'")
    $new = [regex]::Replace($new, "ghBranch\s*=\s*'[^']*'", "ghBranch = '$Branch'")
    # config.json 里的 releases 链接
    $new = [regex]::Replace($new, 'github\.com/[^/]+/[^/]+/releases', "github.com/$GhUser/$GhRepo/releases")
    if ($new -ne $raw) {
        Set-Content -Path $path -Value $new -Encoding UTF8 -NoNewline
        Write-Host "已更新：$path" -ForegroundColor Green
    }
    else {
        Write-Host "无需修改：$path" -ForegroundColor Gray
    }
}

Write-Host "GitHub: $GhUser/$GhRepo @ $Branch" -ForegroundColor Cyan
Replace-Things (Join-Path $root 'lib\core\env.dart')
Replace-Things (Join-Path $root 'config\config.json')

$raw = "https://raw.githubusercontent.com/$GhUser/$GhRepo/$Branch/config/config.json"
$jsd = "https://cdn.jsdelivr.net/gh/$GhUser/$GhRepo@$Branch/config/config.json"

Write-Host ""
Write-Host "你的远程配置地址：" -ForegroundColor Cyan
Write-Host "  $raw"
Write-Host "  $jsd"
Write-Host ""
Write-Host "现在把整个目录 push 到 GitHub，Actions 会自动编译 APK。" -ForegroundColor Green
