$exePath = "C:\APPS\Games\Steam\steamapps\common\Cyberpunk 2077\bin\x64\Cyberpunk2077.exe"

Write-Host "=== Broad string extraction from Cyberpunk2077.exe ===" -ForegroundColor Cyan

$fs = [System.IO.File]::OpenRead($exePath)
$fileSize = $fs.Length
Write-Host "File size: $fileSize bytes ($([Math]::Round($fileSize / 1MB, 2)) MB)"

$buffer = New-Object byte[] $fileSize
$fs.Read($buffer, 0, $fileSize) | Out-Null
$fs.Close()

$text = [System.Text.Encoding]::ASCII.GetString($buffer)

# Extract all printable strings of length >= 6 (null-terminated style)
# Using a simpler approach: split by non-printable chars and filter
Write-Host "`nExtracting printable strings..." -ForegroundColor Cyan

$allStrings = New-Object System.Collections.Generic.List[string]
$currentStart = -1
for ($i = 0; $i -lt $text.Length; $i++) {
    $code = [int]$text[$i]
    if ($code -ge 32 -and $code -le 126) {
        if ($currentStart -lt 0) { $currentStart = $i }
    } else {
        if ($currentStart -ge 0) {
            $len = $i - $currentStart
            if ($len -ge 8) {
                $allStrings.Add($text.Substring($currentStart, $len))
            }
            $currentStart = -1
        }
    }
}

Write-Host "Total strings extracted: $($allStrings.Count)"

# Filter for optimization-related keywords
$keywords = @(
    'Cull', 'culling', 'Culling',
    'Occlusion', 'occlusion',
    'Frustum', 'frustum', 
    'LOD', 'Lod', 'lod',
    'LevelOfDetail',
    'Streaming', 'streaming',
    'Tessellation', 'tessellation',
    'VirtualText', 'virtualtext',
    'HideDistance', 'hideDistance',
    'DrawDistance', 'drawDistance',
    'MaxDistance', 'maxDistance'
)

$matched = @()
foreach ($s in $allStrings) {
    foreach ($kw in $keywords) {
        if ($s.Contains($kw)) {
            $matched += [PSCustomObject]@{ String = $s; Keyword = $kw }
            break
        }
    }
}

Write-Host "`n=== Matched $($matched.Count) optimization-related strings ===" -ForegroundColor Green

$grouped = $matched | Group-Object -Property Keyword | Sort-Object Count -Descending
foreach ($g in $grouped) {
    Write-Host "`n--- $($g.Name) ($($g.Count)) ---" -ForegroundColor Yellow
    foreach ($item in ($g.Group | Select-Object -First 40)) {
        # Truncate long strings
        $display = if ($item.String.Length -gt 150) { $item.String.Substring(0, 150) + '...' } else { $item.String }
        Write-Host "  $display"
    }
}

# Save all matched strings with offsets
$saveLines = @()
foreach ($m in $matched | Sort-Object String -Unique) {
    # Find the offset by searching again
    $idx = $text.IndexOf($m.String)
    $saveLines += "$($m.Keyword)|$idx|$($m.String)"
}
$saveLines | Set-Content "../Optimization2077/exe-matched-strings.txt" -Encoding UTF8
Write-Host "`nSaved to exe-matched-strings.txt"