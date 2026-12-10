$exePath = "C:\APPS\Games\Steam\steamapps\common\Cyberpunk 2077\bin\x64\Cyberpunk2077.exe"

Write-Host "=== Pass 4: CPU Job System, GPU-Driven Rendering & Ray Tracing ===" -ForegroundColor Cyan

$fs = [System.IO.File]::OpenRead($exePath)
$fileSize = $fs.Length
Write-Host "File size: $fileSize bytes ($([Math]::Round($fileSize / 1MB, 2)) MB)"

$buffer = New-Object byte[] $fileSize
$fs.Read($buffer, 0, $fileSize) | Out-Null
$fs.Close()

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

# Keywords targeting CPU job system, GPU-driven rendering, RT acceleration structures, shader/material perf
$keywords = @(
    # --- CPU Job System & Multithreading ---
    'JobSystem', 'jobSystem', 'JobWorker', 'jobWorker',
    'WorkerThread', 'workerThread', 'MainThread', 'mainThread',
    'TaskGraph', 'taskGraph', 'JobFence', 'jobFence',
    'JobDependency', 'jobDependency', 'ParallelFor', 'parallelFor',
    'Multithread', 'multithread', 'ThreadPool', 'threadPool',
    'SyncPoint', 'syncPoint', 'FenceWait', 'fenceWait',
    'WorkSteal', 'workSteal', 'LoadBalance', 'loadBalance',
    'ThreadGroup', 'threadGroup',

    # --- GPU-Driven Rendering & Visibility ---
    'IndirectDraw', 'indirectDraw', 'DrawIndexed', 'drawIndexed',
    'GPUResident', 'gpuResident', 'Meshlet', 'meshlet',
    'HierarchicalZ', 'hierarchicalZ', 'HiZ', 'hiZ',
    'VisibleObject', 'visibleObject', 'InstanceCull', 'instanceCull',
    'ComputeDispatch', 'computeDispatch', 'GPUDriven', 'gpuDriven',
    'VisibilityBuffer', 'visibilityBuffer',

    # --- Ray Tracing Acceleration Structures ---
    'AccelerationStructure', 'accelerationStructure',
    'BottomLevel', 'bottomLevel', 'TopLevel', 'topLevel',
    'BLAS', 'TLAS', 'blas', 'tlas',
    'RayTracing', 'rayTracing', 'PathTracing', 'pathTracing',
    'HitGroup', 'hitGroup', 'ProceduralShape', 'proceduralShape',
    'RayQuery', 'rayQuery', 'ReSTIR', 'restir',
    'GlobalIllumination', 'globalIllumination',

    # --- Shader & Material Performance ---
    'ShaderCache', 'shaderCache', 'PipelineState', 'pipelineState',
    'PSO', 'pso', 'ComputeShader', 'computeShader',
    'VertexShader', 'vertexShader', 'PixelShader', 'pixelShader',
    'FragmentShader', 'fragmentShader',

    # --- Physics & Collision Optimization ---
    'Broadphase', 'broadphase', 'Narrowphase', 'narrowphase',
    'CollisionLOD', 'collisionLOD', 'PhysicsLOD', 'physicsLOD',
    'SleepingBody', 'sleepingBody', 'RigidBody', 'rigidBody',

    # --- Animation & Skinning Optimization ---
    'GPUSkinning', 'gpuSkinning', 'BoneCount', 'boneCount',
    'PoseCache', 'poseCache', 'AnimationEval', 'animationEval'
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

Write-Host "`n=== Matched $($matched.Count) deep-investigation strings ===" -ForegroundColor Green

# Save to file with offsets (project root, same location as part1-3)
$projectRoot = Split-Path (Split-Path $PSCommandPath -Parent) -Parent
$saveFile = Join-Path $projectRoot "exe-matched-strings-part4.txt"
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