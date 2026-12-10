$exePath = "C:\APPS\Games\Steam\steamapps\common\Cyberpunk 2077\bin\x64\Cyberpunk2077.exe"

Write-Host "=== Deep string search - Part 3 ===" -ForegroundColor Cyan

$fs = [System.IO.File]::OpenRead($exePath)
$fileSize = $fs.Length
$buffer = New-Object byte[] $fileSize
$fs.Read($buffer, 0, $fileSize) | Out-Null
$fs.Close()

$text = [System.Text.Encoding]::ASCII.GetString($buffer)

# Extract all printable strings (length >= 8)
Write-Host "Extracting strings..." -ForegroundColor Cyan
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
Write-Host "Total strings: $($allStrings.Count)"

# Part 3 keywords - specific rendering/optimization patterns
$keywords = @(
    'ShaderLOD', 'shaderLod',
    'LightMap', 'lightmap',
    'Impostor', 'impostor',
    'Billboard', 'billboard',
    'HLOD', 'hierarchical',
    'ProxyMesh', 'proxyMesh',
    'Decal', 'decal',
    'Foliage', 'foliage',
    'Grass', 'grass',
    'Crowd', 'crowd',
    'Pool', 'pool',
    'Batch', 'batch',
    'DrawCall', 'drawcall',
    'ResourceStream', 'resourceStream',
    'TextureStream', 'textureStream',
    'MeshStream', 'meshStream'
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

Write-Host "`n=== Matched $($matched.Count) strings ===" -ForegroundColor Green

$grouped = $matched | Group-Object -Property Keyword | Sort-Object Count -Descending
foreach ($g in $grouped) {
    Write-Host "`n--- $($g.Name) ($($g.Count)) ---" -ForegroundColor Yellow
    foreach ($item in ($g.Group | Select-Object -First 25)) {
        $display = if ($item.String.Length -gt 160) { $item.String.Substring(0, 160) + '...' } else { $item.String }
        Write-Host "  $display"
    }
}

$saveLines = @()
foreach ($m in $matched | Sort-Object String -Unique) {
    $idx = $text.IndexOf($m.String)
    $saveLines += "$($m.Keyword)|$idx|$($m.String)"
}
$saveLines | Set-Content "../Optimization2077/exe-matched-strings-part3.txt" -Encoding UTF8
Write-Host "`nSaved to exe-matched-strings-part3.txt"