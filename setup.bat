@echo off
chcp 65001 >nul
echo ============================================
echo  一键部署脚本启动器
echo ============================================
echo.

:: 检查管理员权限（VC_redist 安装需要管理员权限）
net session >nul 2>&1
if %errorlevel% equ 0 goto :run

:: 未以管理员运行，尝试提权重新启动
echo [信息] 需要管理员权限，正在请求提权...
powershell -Command "Start-Process -FilePath '%~f0' -Verb RunAs -Wait" >nul 2>&1
if %errorlevel% neq 0 (
    echo.
    echo [错误] 无法获取管理员权限，脚本已退出。
    echo        请右键点击 setup.bat 选择"以管理员身份运行"后重试。
    pause
    exit /b 1
)
exit /b 0

:run
:: 以绕过执行策略的方式运行 PowerShell 脚本
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup.ps1"

if %errorlevel% neq 0 (
    echo.
    echo [错误] 脚本执行失败，退出码：%errorlevel%
    pause
    exit /b %errorlevel%
)

echo.
echo 按任意键退出...
pause >nul
