# Phase 4 audit: evidence-framework consistency across all docs.
# 1) Structure flags: Data sources / Verified / Strong inference / Hypothesis / Open Questions / Negative results
# 2) Offset spot-check: sample offsets cited in each doc and verify they exist as "|<offset>|" rows in the string files.

$root = Split-Path $PSScriptRoot -Parent
$dataFiles = @(
    (Join-Path $root 'exe-matched-strings.txt'),
    (Join-Path $root 'exe-matched-strings-part2.txt'),
    (Join-Path $root 'exe-matched-strings-part3.txt'),
    (Join-Path $root 'exe-matched-strings-part4.txt'),
    (Join-Path $root 'exe-matched-strings-part5.txt')
) | Where-Object { Test-Path $_ }

Write-Host "Data files: $($dataFiles.Count)" -ForegroundColor Cyan

# Load all data-file offset tokens once into a HashSet for fast lookup
$offsetSet = [System.Collections.Generic.HashSet[string]]::new()
foreach ($f in $dataFiles) {
    foreach ($line in [System.IO.File]::ReadLines($f)) {
        # lines look like: keyword|offset|string  (part1/2/3 may have file prefix)
        if ($line -match '\|(\d{7,9})\|') { [void]$offsetSet.Add($Matches[1]) }
    }
}
Write-Host "Unique offsets in data files: $($offsetSet.Count)" -ForegroundColor Cyan

$docs = Get-ChildItem (Join-Path $root 'docs') -Filter '*.md' | Sort-Object Name
foreach ($d in $docs) {
    $t = [System.IO.File]::ReadAllText($d.FullName)

    # Structure flags
    $flags = New-Object System.Collections.Generic.List[string]
    foreach ($p in @('Data sources','Verified','Strong inference','Hypothesis','Open [Qq]uestions|[Rr]untime verification|Runtime Targets','Negative')) {
        if ($t -match $p) { $flags.Add('Y') } else { $flags.Add('.') }
    }

    # Offset spot-check (unique offsets, cap at 40 per doc for speed)
    $offsets = [regex]::Matches($t, '(?<![\d.])7[0-9]{7}(?![\d])') | ForEach-Object { $_.Value } | Select-Object -Unique
    $sample = @($offsets | Select-Object -First 40)
    $verified = 0
    foreach ($o in $sample) { if ($offsetSet.Contains($o)) { $verified++ } }

    $line = '{0,-38} DS:{1} V:{2} SI:{3} H:{4} OQ:{5} NR:{6} | offsets sampled={7,2} verified={7,2}' -f `
        $d.Name, $flags[0], $flags[1], $flags[2], $flags[3], $flags[4], $flags[5], $verified, $sample.Count
    Write-Host $line
}