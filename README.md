# caigoubushu — 一键部署脚本

将需要的文件上传到本仓库后，双击 `setup.bat` 即可完成全部安装步骤。

## 仓库文件准备（管理员操作）

请将以下文件上传到本仓库根目录（`main` 分支）：

| 文件名 | 说明 |
|---|---|
| `DirectX_Repair.7z` | DirectX 修复工具压缩包 |
| `Release10.7z` | Release10 压缩包 |
| `TargetDetectionDevTool_0.2.3.exe` | 目标检测开发工具 |
| `VC_redist.x64.exe` | Visual C++ 运行库安装包 |

## 使用方法

1. 右键点击 `setup.bat` → **以管理员身份运行**（或直接双击，脚本会自动提权）
2. 等待脚本自动完成以下步骤：
   1. 从本 GitHub 仓库下载所有文件
   2. 解压 `DirectX_Repair.7z` 和 `Release10.7z`
   3. 将 `TargetDetectionDevTool_0.2.3.exe` 复制到 `Release10` 目录
   4. 静默安装 `VC_redist.x64.exe`（修复 Visual C++ 运行环境）
   5. 运行 DirectX_Repair 修复 DirectX
   6. 删除下载的压缩包（其他文件保留）

## 系统要求

- Windows 10 / Windows 11（64 位）
- 需要管理员权限（用于安装 VC++ 运行库）
- 需要网络连接（用于从 GitHub 下载文件）
- 脚本会在首次运行时自动下载 7-Zip 独立版（如果系统未安装 7-Zip）
