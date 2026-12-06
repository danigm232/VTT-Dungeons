param([switch]$ImportOnly, [switch]$UsePreparedProject)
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
$project = Join-Path $root 'runtime\godot-table'
$cache = Join-Path $project '.godot\global_script_class_cache.cfg'
if ($UsePreparedProject) {
    if ($ImportOnly) { throw 'Elige importar o reutilizar el proyecto preparado.' }
    if (-not (Test-Path -LiteralPath $cache)) { throw 'No hay un proyecto Godot preparado.' }
} else {
    & node (Join-Path $PSScriptRoot 'build-godot-table.mjs')
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    $importManifest = Join-Path $project '.table-import-manifest.json'
    if (-not (Test-Path -LiteralPath $importManifest)) { $importManifest = Join-Path $project '.table-build.json' }
    $signature = (Get-FileHash -LiteralPath $importManifest).Hash
    $stamp = Join-Path $project '.godot\table-imported.txt'
    if (-not (Test-Path -LiteralPath $cache) -or -not (Test-Path -LiteralPath $stamp) -or
        (Get-Content -LiteralPath $stamp -Raw).Trim() -ne $signature) {
        Write-Host 'Importando mapas. La primera vez puede tardar varios minutos.'
        & $godot --headless --path $project --editor --import
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        Set-Content -LiteralPath $stamp -Value $signature -Encoding ascii
    }
}
if (-not $ImportOnly) {
    $network = Get-Content -LiteralPath (Join-Path $project 'table\network.json') -Raw | ConvertFrom-Json
    $relay = $null
    $gameArgs = @('--path', $project)
    try {
        if ($network.address -ne '127.0.0.1') {
            $relayScript = Join-Path $PSScriptRoot 'godot-table-relay.mjs'
            try {
                $relayInfo = New-Object System.Diagnostics.ProcessStartInfo
                $relayInfo.FileName = (Get-Command node -ErrorAction Stop).Source
                $relayInfo.Arguments = '"{0}" "{1}"' -f $relayScript, $project
                $relayInfo.UseShellExecute = $false
                $relayInfo.CreateNoWindow = $true
                $relayInfo.RedirectStandardOutput = $true
                $relayInfo.RedirectStandardError = $true
                $relay = [System.Diagnostics.Process]::Start($relayInfo)
                $relayReady = $relay.StandardOutput.ReadLineAsync()
                $relayErrors = $relay.StandardError.ReadToEndAsync()
                if (-not $relayReady.Wait(5000)) { throw 'El mando no confirmo su arranque.' }
                if ($relayReady.Result -notlike 'Mando Stormwreck: *' -or $relay.HasExited) {
                    if ($relayErrors.Wait(1000) -and $relayErrors.Result) { throw $relayErrors.Result.Trim() }
                    throw 'El mando se cerro durante el arranque.'
                }
            } catch {
                Write-Warning "Se abrira la Mesa en modo local, sin mando movil. $($_.Exception.Message)"
                $gameArgs += @('--', '--table-local-only')
                if ($relay -and -not $relay.HasExited) { $relay.Kill() }
            }
        }
        & $godot @gameArgs
        exit $LASTEXITCODE
    } finally {
        if ($relay) {
            if (-not $relay.HasExited) { $relay.Kill() }
            $relay.Dispose()
        }
    }
}
