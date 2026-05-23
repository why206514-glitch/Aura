@echo off
chcp 65001 >nul
echo ════════════════════════════════════
echo   Aura 一键构建 + 安装
echo ════════════════════════════════════
echo.

cd /d C:\Users\31352\Desktop\OH-WorkSpace\aura

echo [1/3] 检查设备连接...
adb devices | findstr "device$" >nul
if errorlevel 1 (
    echo ❌ 未检测到设备！请确认：
    echo    1. USB 连接手机并开启「开发者选项 → USB 调试」
    echo    2. 或已配置无线 ADB
    echo.
    pause
    exit /b 1
)
echo ✅ 设备已连接

echo.
echo [2/3] 构建 APK...
call flutter build apk --debug 2>&1 | findstr /i "Built\|error\|FAILURE"
if errorlevel 1 (
    echo ❌ 构建失败
    pause
    exit /b 1
)

echo.
echo [3/3] 安装到设备...
adb install -r build\app\outputs\flutter-apk\app-debug.apk 2>&1 | findstr /i "Success\|Failure"
if errorlevel 1 (
    echo ❌ 安装失败
    pause
    exit /b 1
)

echo.
echo ✅ 完成！已在手机上安装新版 Aura
pause
