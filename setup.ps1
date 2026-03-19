# =============================================================================
# setup.ps1 - 一键部署脚本
# 从 GitHub 仓库下载所有文件，解压、配置并运行环境修复工具
# =============================================================================

$ErrorActionPreference = "Stop"

# ---- 配置 ---------------------------------------------------------------
$RepoOwner  = "alantam0817"
$RepoName   = "caigoubushu"
$Branch     = "main"
$ApiBase    = "https://api.github.com/repos/$RepoOwner/$RepoName/contents"
$RawBase    = "https://raw.githubusercontent.com/$RepoOwner/$RepoName/$Branch"

# 工作目录：脚本所在目录
$WorkDir    = $PSScriptRoot
if (-not $WorkDir) { $WorkDir = (Get-Location).Path }

# 7-Zip 独立命令行工具（若系统未安装则自动下载）
$7zExe      = Join-Path $WorkDir "7za.exe"
$7zDownload = "https://www.7-zip.org/a/7za920.zip"

# GitHub API 认证（可选）：若设置了 GITHUB_TOKEN 环境变量则使用，以提升 API 限额
$GitHubToken = $env:GITHUB_TOKEN
# ==========================================================================

function Write-Step([string]$msg) {
    Write-Host "`n>>> $msg" -ForegroundColor Cyan
}

function Get-GitHubFiles {
    param([string]$ApiUrl, [string]$LocalBase)
    $headers = @{ "User-Agent" = "setup-script" }
    if ($GitHubToken) { $headers["Authorization"] = "Bearer $GitHubToken" }

    try {
        $items = Invoke-RestMethod -Uri $ApiUrl -Headers $headers
    } catch {
        $statusCode = $_.Exception.Response.StatusCode.value__
        if ($statusCode -eq 403 -or $statusCode -eq 429) {
            throw "GitHub API 访问受限（HTTP $statusCode）。请稍后重试，或设置环境变量 GITHUB_TOKEN 以提升 API 限额。"
        } elseif ($statusCode -eq 404) {
            throw "未找到仓库或路径（HTTP 404）。请确认仓库 '$RepoOwner/$RepoName' 已存在且为公开仓库。"
        } else {
            throw "GitHub API 请求失败（HTTP $statusCode）：$($_.Exception.Message)"
        }
    }

    foreach ($item in $items) {
        if ($item.type -eq "file") {
            $dest = Join-Path $LocalBase $item.name
            Write-Host "  下载: $($item.name)"
            $rawUrl = "$RawBase/$($item.path)"
            try {
                Invoke-WebRequest -Uri $rawUrl -OutFile $dest -UseBasicParsing
            } catch {
                throw "下载文件失败：$($item.name)。原因：$($_.Exception.Message)"
            }
        } elseif ($item.type -eq "dir") {
            $subDir = Join-Path $LocalBase $item.name
            New-Item -ItemType Directory -Path $subDir -Force | Out-Null
            Get-GitHubFiles -ApiUrl $item.url -LocalBase $subDir
        }
    }
}

function Ensure-7zip {
    # 先检查系统中常见位置
    $candidates = @(
        "7z.exe",
        "C:\Program Files\7-Zip\7z.exe",
        "C:\Program Files (x86)\7-Zip\7z.exe",
        $7zExe
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { return $c }
    }
    # 下载独立版 7za.exe
    Write-Host "  未找到 7-Zip，正在下载独立版 7za.exe ..."
    $tmpZip = Join-Path $env:TEMP "7za920.zip"
    Invoke-WebRequest -Uri $7zDownload -OutFile $tmpZip -UseBasicParsing

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    # 逐个解压，覆盖已有文件（避免 ExtractToDirectory 遇到已有文件时报错）
    $zip = [System.IO.Compression.ZipFile]::OpenRead($tmpZip)
    try {
        foreach ($entry in $zip.Entries) {
            $destPath = Join-Path $env:TEMP $entry.FullName
            if ($entry.FullName.EndsWith("/")) {
                New-Item -ItemType Directory -Path $destPath -Force | Out-Null
            } else {
                [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $destPath, $true)
            }
        }
    } finally {
        $zip.Dispose()
    }

    $extracted = Join-Path $env:TEMP "7za.exe"
    if (Test-Path $extracted) {
        Copy-Item $extracted $7zExe -Force
        return $7zExe
    }
    throw "无法获取 7-Zip，请手动安装后重试。"
}

# ============================================================
# 步骤 1：从 GitHub 下载所有文件
# ============================================================
Write-Step "步骤 1/5：从 GitHub 仓库下载所有文件"
Get-GitHubFiles -ApiUrl $ApiBase -LocalBase $WorkDir

# ============================================================
# 步骤 2：解压 DirectX_Repair.7z 和 Release10.7z
# ============================================================
Write-Step "步骤 2/5：解压压缩包"
$sevenZip = Ensure-7zip

$archives = @("DirectX_Repair.7z", "Release10.7z")
foreach ($archive in $archives) {
    $archivePath = Join-Path $WorkDir $archive
    if (-not (Test-Path $archivePath)) {
        Write-Warning "  未找到 $archive，跳过解压。"
        continue
    }
    $extractDir = Join-Path $WorkDir ([System.IO.Path]::GetFileNameWithoutExtension($archive))
    Write-Host "  解压: $archive -> $extractDir"
    # 使用 7-Zip 解压；将 stderr 输出到控制台，过滤正常进度信息
    $output = & $sevenZip x "$archivePath" "-o$extractDir" -y 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host $output
        throw "解压 $archive 失败（退出码 $LASTEXITCODE）"
    }
}

# ============================================================
# 步骤 3：将 TargetDetectionDevTool_0.2.3.exe 放入 Release10 目录
# ============================================================
Write-Step "步骤 3/5：复制 TargetDetectionDevTool_0.2.3.exe 到 Release10 目录"
# 该文件应直接下载到工作目录根，不需要递归搜索
$toolExe   = Join-Path $WorkDir "TargetDetectionDevTool_0.2.3.exe"
$release10 = Join-Path $WorkDir "Release10"

if (-not (Test-Path $toolExe)) {
    Write-Warning "  未找到 TargetDetectionDevTool_0.2.3.exe，跳过复制。"
} else {
    if (-not (Test-Path $release10)) {
        New-Item -ItemType Directory -Path $release10 -Force | Out-Null
    }
    $destTool = Join-Path $release10 "TargetDetectionDevTool_0.2.3.exe"
    Write-Host "  复制: $toolExe -> $destTool"
    Copy-Item $toolExe $destTool -Force
}

# ============================================================
# 步骤 4：运行 VC_redist.x64.exe 修复运行环境
# ============================================================
Write-Step "步骤 4/5：运行 VC_redist.x64.exe 修复运行环境"
# 该文件应直接下载到工作目录根，不需要递归搜索
$vcRedist = Join-Path $WorkDir "VC_redist.x64.exe"
if (-not (Test-Path $vcRedist)) {
    Write-Warning "  未找到 VC_redist.x64.exe，跳过安装。"
} else {
    Write-Host "  运行: $vcRedist"
    $proc = Start-Process -FilePath $vcRedist -ArgumentList "/install", "/quiet", "/norestart" -Wait -PassThru
    # 0    = 安装成功
    # 1638 = 已安装相同或更高版本，无需操作
    # 3010 = 安装成功，但需要重启才能生效
    if ($proc.ExitCode -notin @(0, 1638, 3010)) {
        Write-Warning "  VC_redist 退出码: $($proc.ExitCode)（可能需要手动处理）"
    } elseif ($proc.ExitCode -eq 3010) {
        Write-Warning "  VC 运行环境修复完成，但需要重启计算机后才能完全生效。"
    } else {
        Write-Host "  VC 运行环境修复完成。"
    }
}

# ============================================================
# 步骤 5：运行 DirectX_Repair
# ============================================================
Write-Step "步骤 5/5：运行 DirectX_Repair"
$dxRepairDir = Join-Path $WorkDir "DirectX_Repair"
$dxRepairExe = $null
if (Test-Path $dxRepairDir) {
    $dxRepairExe = Get-ChildItem -Path $dxRepairDir -Filter "*.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
}
if (-not $dxRepairExe) {
    # 也尝试在工作目录中查找带 DirectX_Repair 前缀的 exe
    $dxRepairExe = Get-ChildItem -Path $WorkDir -Filter "DirectX_Repair*.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
}
if (-not $dxRepairExe) {
    Write-Warning "  未找到 DirectX_Repair 可执行文件，跳过修复。"
} else {
    Write-Host "  运行: $($dxRepairExe.FullName)"
    Start-Process -FilePath $dxRepairExe.FullName -Wait
}

# ============================================================
# 清理：删除下载的压缩包
# ============================================================
Write-Step "清理：删除下载的压缩包"
foreach ($archive in $archives) {
    $archivePath = Join-Path $WorkDir $archive
    if (Test-Path $archivePath) {
        Remove-Item $archivePath -Force
        Write-Host "  已删除: $archive"
    }
}

Write-Host "`n✅ 所有步骤执行完毕！" -ForegroundColor Green
