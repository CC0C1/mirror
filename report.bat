@echo off
chcp 65001 >nul
title 目录快照生成器

echo 正在生成项目目录结构...
echo 项目根目录: %cd% > report.txt
echo ========================================== >> report.txt
echo. >> report.txt
echo [目录结构] >> report.txt

for /f "delims=" %%d in ('dir /s /b /ad ^| findstr /v "\.godot" ^| findstr /v "\.git"') do (
    echo %%d >> report.txt
)

echo. >> report.txt
echo [文件列表] >> report.txt

for /f "delims=" %%f in ('dir /s /b /a-d ^| findstr /v "\.godot" ^| findstr /v "\.git"') do (
    echo %%f >> report.txt
)

echo. >> report.txt
echo ========================================== >> report.txt
echo ✅ 报告已生成: report.txt
echo 请打开 report.txt，复制全部内容后粘贴给我。
pause