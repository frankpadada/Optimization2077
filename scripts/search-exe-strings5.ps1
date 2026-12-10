$exePath = "C:\APPS\Games\Steam\steamapps\common\Cyberpunk 2077\bin\x64\Cyberpunk2077.exe"

Write-Host "=== Pass 5: Transparency/Overdraw, Async Compute, Animation/Skinning, Post-Processing ===" -ForegroundColor Cyan

$fs = [System.IO.File]::OpenRead($exePath)
$fileSize = $fs.Length
Write-Host "File size: $fileSize bytes ($([Math]::Round($fileSize / 1MB, 2)) MB)"

$buffer = New-Object byte[] $fileSize
$fs.Read($buffer, 0, $fileSize) | Out-Null
$fs.Dispose()

$text = [System.Text.Encoding]::ASCII.GetString($buffer)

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

# Keywords targeting remaining roadmap areas (docs 15-19)
$keywords = @(
    # --- Transparency & Overdraw (doc 15) ---
    'Overdraw', 'overdraw', 'Translucenc', 'translucenc',
    'BlendMode', 'blendMode', 'AlphaTest', 'alphaTest',
    'DitherFade', 'ditherFade', 'TransparentSort', 'transparentSort',

    # --- Async Compute & GPU Scheduling (doc 16) ---
    'AsyncCompute', 'asyncCompute', 'CopyQueue', 'copyQueue',
    'ComputeQueue', 'computeQueue', 'GraphicsQueue', 'graphicsQueue',
    'QueuePriority', 'queuePriority', 'SignalEvent', 'signalEvent',
    'WaitForGPU', 'waitForGpu', 'GPUFence', 'gpuFence',
    'TimestampQuery', 'timestampQuery', 'AsyncTask',

    # --- Animation & Skinning (doc 18) ---
    'SkeletalAnim', 'skeletalAnim', 'SkinningData', 'skinningData',
    'ComputeSkinning', 'computeSkinning', 'BoneMatrix', 'boneMatrix',
    'AnimationMorph', 'animationMorph', 'AnimNode', 'animNode',
    'PoseBuffer', 'poseBuffer', 'AnimCommand', 'animCommand',
    'TickRate', 'tickRate', 'LODBoneCount',

    # --- Post-Processing & Reconstruction (doc 19) ---
    'Tonemap', 'tonemap', 'Bloom', 'bloom', 'MotionBlur', 'motionBlur',
    'TemporalAA', 'temporalAA', 'DLSS', 'dlss', 'XeSS', 'xess',
    'FSR', 'fidelityfx', 'Denoiser', 'denoiser', 'ScreenSpaceRay',
    'AmbientOcclusionQuality', 'Exposure', 'exposure',
    'ChromaticAberration', 'chromaticAberration', 'LensFlare'
)

$matched = New-Object System.Collections.Generic.List[PSCustomObject]
foreach ($s in $allStrings) {
    foreach ($kw in $keywords) {
        if ($s.Contains($kw)) {
            $offset = $text.IndexOf($s)
            $matched.Add([PSCustomObject]@{ 
                String = $s; Keyword = $kw; Offset = $offset 
            })
            break
        }
    }
}

Write-Host "`n=== Matched $($matched.Count) remaining-area strings ===" -ForegroundColor Green

# Save to file with offsets (project root, same location as part1-4)
$projectRoot = Split-Path (Split-Path $PSCommandPath -Parent) -Parent
$saveFile = Join-Path $projectRoot "exe-matched-strings-part5.txt"
$saveLines = New-Object System.Collections.Generic.List[string]
foreach ($m in ($matched | Sort-Object String -Unique)) {
    $offset = $text.IndexOf($m.String)
    $saveLines.Add("$($m.Keyword)|$offset|$($m.String)")
}

$saveLines | Out-File -FilePath $saveFile -Encoding utf8
Write-Host "`nSaved to: $saveFile" -ForegroundColor Green
Write-Host "Total unique strings saved: $($saveLines.Count)"

# Print grouped summary
$grouped = $matched | Group-Object -Property Keyword | Sort-Object Count -Descending
foreach ($g in $grouped) {
    Write-Host "`n--- $($g.Name) ($($g.Count)) ---" -ForegroundColor Yellow
    foreach ($item in ($g.Group | Select-Object -First 30)) {
        $display = if ($item.String.Length -gt 160) { $item.String.Substring(0, 160) + '...' } else { $item.String }
        Write-Host "  [$($item.Offset)] $display"
    }
}