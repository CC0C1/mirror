# patch.ps1 - 支持 UTF-8 无 BOM 且换行符转为 LF
$ErrorActionPreference = "Stop"

$patchFile = "patch.txt"
if (-not (Test-Path $patchFile)) {
    Write-Host "错误: 未找到 patch.txt"
    exit 1
}

$content = Get-Content -Path $patchFile -Raw -Encoding UTF8
$blocks = $content -split "---"

foreach ($block in $blocks) {
    $block = $block.Trim()
    if ($block -eq "") { continue }

    # 匹配 "文件: 路径"
    if ($block -match "(?m)^文件:\s*(.+?)\s*$") {
        $filePath = $matches[1].Trim()
        # 提取内容（去掉第一行）
        $lines = $block -split "`n"
        $fileContent = @()
        $inContent = $false
        foreach ($line in $lines) {
            if (-not $inContent) {
                if ($line -match "^文件:") { $inContent = $true }
                continue
            }
            $fileContent += $line
        }
        $fileContent = ($fileContent -join "`n").Trim()
        if ($fileContent -eq "") {
            Write-Host "  [跳过] $filePath (空内容)"
            continue
        }

        # 确保目录存在
        $dir = Split-Path $filePath -Parent
        if ($dir) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }

        # 将换行符统一为 LF
        $fileContent = $fileContent -replace "`r`n", "`n"

        # 以 UTF-8 无 BOM 写入
        $utf8 = New-Object System.Text.UTF8Encoding $false
        [System.IO.File]::WriteAllText($filePath, $fileContent, $utf8)

        Write-Host "  [写入] $filePath (LF, UTF-8无BOM)"
    }
}

Write-Host "补丁应用完成。"