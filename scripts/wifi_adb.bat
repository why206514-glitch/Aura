@echo off
chcp 65001 >nul
echo ════════════════════════════════════
echo   Aura — 无线 ADB 连接工具
echo ════════════════════════════════════
echo.
echo 前提：手机和电脑在同一个 WiFi 下
echo.
echo 第一步：手机用 USB 连一次电脑，运行：
echo   adb tcpip 5555
echo.
echo 第二步：拔掉 USB 线，输入手机的 IP 地址：
echo.

set /p IP="手机 IP 地址: "

if "%IP%"=="" (
    echo ❌ IP 不能为空
    pause
    exit /b 1
)

echo.
echo 正在连接 %IP%:5555 ...
adb connect %IP%:5555

echo.
echo 连接结果如上。
echo 连接成功后，直接双击 install.bat 就能无线安装新版 Aura
echo.
echo 如需断开：adb disconnect
echo.

pause
