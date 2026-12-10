$filePath = "C:\APPS\Games\Steam\steamapps\common\Cyberpunk 2077\bin\x64\cyberpunk2077_addresses.json"

Write-Host "=== Full content search for optimization terms ===" -ForegroundColor Cyan

$c = [System.IO.File]::ReadAllText($filePath)
Write-Host "File length: $($c.Length)"

# Search raw content for optimization-related strings (case-insensitive)
$searchTerms = @(
    'Cull', 'culling',
    'Occlusion', 'occlusion', 
    'Frustum', 'frustum',
    'LOD', 'lod',
    'LevelOfDetail',
    'Streaming', 'streaming',
    'Tessellation', 'tessellation'
)

foreach ($term in $searchTerms) {
    Write-Host "`n=== Term: '$term' ===" -ForegroundColor Yellow
    $idx = 0
    $count = 0
    while (($idx = $c.IndexOf($term, $idx)) -ge 0) {
        $start = [Math]::Max(0, $idx - 50)
        $end = [Math]::Min($c.Length, $idx + $term.Length + 80)
        $snippet = $c.Substring($start, $end - $start)
        
        # Clean up for display
        Write-Host ("  [{0}] ...{1}..." -f $count, $snippet.Replace("`n"," ").Replace("`r",""))
        
        $idx += $term.Length
        $count++
        if ($count -ge 25) { 
            Write-Host "  ... (showing first 25)"
            break 
        }
    }
    Write-Host "  Total: $count"
}