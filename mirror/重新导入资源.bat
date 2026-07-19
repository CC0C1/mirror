@echo off
chcp 65001 >nul
echo ========================================
echo   Godot 资源重新导入工具
echo   修改PNG/JPG后双击运行此脚本
echo ========================================
echo.

set GODOT="E:\steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe"
set PROJECT="g:\godot4.7\mirror"

echo [1/3] 重新导入所有资源...
%GODOT% --headless --path %PROJECT% --import
if %errorlevel% neq 0 (
    echo [警告] 导入过程有错误，请检查上方输出
) else (
    echo [完成] 资源导入成功
)

echo.
echo [2/3] 验证项目可运行...
%GODOT% --headless --path %PROJECT% --quit-after 60
if %errorlevel% equ 0 (
    echo [完成] 项目运行正常
) else (
    echo [错误] 项目有编译或运行错误
)

echo.
echo [3/3] 完成！现在可以打开Godot编辑器查看更新后的资源
echo.
pause
