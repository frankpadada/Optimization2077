param(
    [string]$ArchivePath = "C:\APPS\Games\Steam\steamapps\common\Cyberpunk 2077\archive\pc\content\basegame_4_gamedata.archive"
)

Write-Host "=== Archive Header Scan ===" -ForegroundColor Cyan
Write-Host "File: $ArchivePath`n"

$fs = [System.IO.File]::OpenRead($ArchivePath)

# --- 1. Dump first 512 bytes as hex + ascii ---
$headerSize = 512
$buffer = New-Object byte[] $headerSize
$fs.Read($buffer, 0, $headerSize) | Out-Null

Write-Host "--- First $headerSize bytes (hex dump) ---" -ForegroundColor Yellow
for ($row = 0; $row -lt 32; $row++) {
    $slice = $buffer[($row * 16)..(($row * 16) + 15)]
    $hex = ($slice | ForEach-Object { $_.ToString("X2") }) -join ' '
    $ascii = ($slice | ForEach-Object { if ($_ -ge 32 -and $_ -le 126) { [char]$_ } else { '.' } }) -join ''
    Write-Host ("{0:X8}  {1,-47}  {2}" -f $row * 16, $hex, $ascii)
}

# --- 2. Look for known magic bytes anywhere in first 4MB ---
Write-Host "`n--- Magic byte scan (first 4 MB) ---" -ForegroundColor Yellow
$scanSize = [Math]::Min(4 * 1024 * 1024, $fs.Length)
$small = New-Object byte[] $scanSize
$fs.Position = 0
$fs.Read($small, 0, $scanSize) | Out-Null
$text = [System.Text.Encoding]::ASCII.GetString($small)

$magics = @('CWM', 'RE4R', 'XB3', 'REDBits')  # CWM=archive header (W2OLR), REDbits=CDPR content hash, XB3=XB3 header
foreach ($m in $magics) {
    $idx = $text.IndexOf($m)
    Write-Host ("{0,-10} -> offset {1}" -f $m, $idx)
}

# --- 3. Search whole file (streaming chunks) for printable filename-like strings ---
Write-Host "`n--- Filename sample scan: extension histogram across whole file ---" -ForegroundColor Yellow

$ErrorActionPreference = 'Stop'
$exts = @{}
[long]$chunkSize = 16 * 1024 * 1024
[long]$overlap = 64
$pos = [long]0
$sb = New-Object System.Text.StringBuilder
$rx = [regex]'[\x20-\x7E]{6,}'

$sampleNames = New-Object System.Collections.Generic.List[string]

while ($pos -lt $fs.Length) {
    $readLen = [int][Math]::Min([long]$chunkSize, [long]($fs.Length - $pos))
    $buf = New-Object byte[] ($readLen + $overlap)
    $fs.Position = $pos
    $got = $fs.Read($buf, 0, $buf.Length)
    if ($got -le 0) { break }
    $chunkText = [System.Text.Encoding]::ASCII.GetString($buf, 0, [Math]::Min($got, $readLen + $overlap))

    foreach ($mm in $rx.Matches($chunkText)) {
        $s = $mm.Value.TrimEnd()
        if ($s -match '\.([A-Za-z0-9]{1,6})$') {
            $ext = $Matches[1].ToLower()
            if ($exts.ContainsKey($ext)) { $exts[$ext]++ } else { $exts[$ext] = 1 }
        }
        # collect interesting names (skip noise) - keep first few thousand unique-ish
        if ($sampleNames.Count -lt 5000 -and $s.Length -ge 8 -and $s -match '^[A-Za-z0-9_.\-/\\]+$') {
            $sampleNames.Add($s)
        }
    }
    $pos += $readLen
}

Write-Host "Extension frequency (top 40):"
$exts.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 40 | ForEach-Object {
    Write-Host ("  .{0,-8} {1}" -f $_.Key, $_.Value)
}

# Save raw samples for inspection (project root, same location as part1-4 files)
$projectRoot = Split-Path (Split-Path $PSCommandPath -Parent) -Parent
$sampleFile = Join-Path $projectRoot "archive-name-samples.txt"
Write-Host "`nTotal sample names collected: $($sampleNames.Count)"
$sampleNames | Select-Object -Unique | Out-File -FilePath $sampleFile -Encoding utf8
Write-Host "Saved unique samples to: $sampleFile"

$fs.Dispose()
Write-Host "Done."