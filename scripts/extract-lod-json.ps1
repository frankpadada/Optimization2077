$exePath = "C:\APPS\Games\Steam\steamapps\common\Cyberpunk 2077\bin\x64\Cyberpunk2077.exe"

Write-Host "=== Extracting visual_controller_lod_distances.json reference ===" -ForegroundColor Cyan

$fs = [System.IO.File]::OpenRead($exePath)
$fileSize = $fs.Length
$buffer = New-Object byte[] $fileSize
$fs.Read($buffer, 0, $fileSize) | Out-Null
$fs.Close()

$text = [System.Text.Encoding]::ASCII.GetString($buffer)

# Find the LOD distances JSON reference
$searchTerm = 'visual_controller_lod_distances.json'
$idx = $text.IndexOf($searchTerm)
Write-Host "Found '$searchTerm' at offset: $idx"

if ($idx -gt 0) {
    # Get context around it (2000 chars before and after)
    $start = [Math]::Max(0, $idx - 2000)
    $end = [Math]::Min($text.Length, $idx + 3000)
    $snippet = $text.Substring($start, $end - $start)
    
    # Clean and display
    Write-Host "`nContext around the JSON reference:" -ForegroundColor Yellow
    foreach ($ch in $snippet.ToCharArray()) {
        $code = [int]$ch
        if ($code -ge 32 -and $code -le 126) {
            Write-Host $ch -NoNewline
        } else {
            Write-Host '|' -NoNewline
        }
    }
    Write-Host ''
}

# Also search for LOD distance related strings nearby
Write-Host "`n=== Searching for 'LOD' near offset $idx ===" -ForegroundColor Cyan
$lodIdx = [Math]::Max(0, $idx - 5000)
$window = $text.Substring($lodIdx, 15000)

$lodMatches = [regex]::Matches($window, '[A-Za-z_][A-Za-z0-9_]*[Ll][Oo][Dd][A-Za-z0-9_]*')
foreach ($m in $lodMatches | Select-Object -First 50) {
    Write-Host "  $($m.Value)"
}