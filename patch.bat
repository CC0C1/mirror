@echo off
chcp 65001 >nul
title 应用补丁
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0patch.ps1"
pause