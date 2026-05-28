@echo off
REM Aura 安装脚本 - 保留用户数据
REM 使用 adb install -r 保留数据，--dart-define 注入 API Key
echo === 构建 Release APK ===
call flutter build apk --release --dart-define=ARK_API_KEY=ark-f96164d4-39e0-43ae-aa55-6767f6f76b8f-dc144 --dart-define=ASR_API_KEY=8abc167f-dab5-41de-8676-3c1bd6b886bf
if %ERRORLEVEL% NEQ 0 (
    echo 构建失败！
    pause
    exit /b 1
)
echo.
echo === 安装到手机（保留数据） ===
adb install -r build\app\outputs\flutter-apk\app-release.apk
echo.
echo === 完成 ===
echo 版本 1.0.0+1 | 数据已保留
pause
