@echo off
chcp 65001 >nul
title Aura Auto Clicker
cd /d "%~dp0.."
python scripts/auto_clicker.py
pause
