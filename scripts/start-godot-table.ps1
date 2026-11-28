param([switch]$ImportOnly)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root
$godot = Get-Command godot -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
if (-not $godot) {
    $folders = @(
        (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Microsoft\WinGet\Packages'),
        (Join-Path $env:USERPROFILE 'AppData\Local\Microsoft\WinGet\Packages'),
        (Join-Path $env:ProgramFiles 'Godot')
    )
    foreach ($folder in $folders) {
        if (Test-Path -LiteralPath $folder) {
            $godot = Get-ChildItem -LiteralPath $folder -File -Recurse -Filter 'Godot_v*_win64_console.exe' |
                Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName
            if ($godot) { break }
        }
    }
}
if (-not $godot) { throw 'Instala Godot 4 con su ejecutable de consola, o añade godot al PATH.' }
& node (Join-Path $PSScriptRoot 'build-godot-table.mjs')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$project = Join-Path $root 'runtime\godot-table'
$signature = (Get-FileHash -LiteralPath (Join-Path $project '.table-build.json')).Hash
$stamp = Join-Path $project '.godot\table-imported.txt'
$cache = Join-Path $project '.godot\global_script_class_cache.cfg'
if (-not (Test-Path -LiteralPath $cache) -or -not (Test-Path -LiteralPath $stamp) -or
    (Get-Content -LiteralPath $stamp -Raw).Trim() -ne $signature) {
    Write-Host 'Importando mapas. La primera vez puede tardar varios minutos.'
    & $godot --headless --path $project --editor --import
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    Set-Content -LiteralPath $stamp -Value $signature -Encoding ascii
}
if (-not $ImportOnly) {
    & $godot --path $project
    exit $LASTEXITCODE
}
