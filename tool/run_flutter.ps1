param(
  [switch] $Web,
  [ValidateSet('run', 'build')]
  [string] $Action = 'run',
  [string] $Device = 'chrome',
  [ValidateRange(1, 65535)]
  [int] $WebPort = 5173
)

$repoRoot = Split-Path -Parent $PSScriptRoot
$envFile = Join-Path $repoRoot '.env'
if (-not (Test-Path $envFile)) {
  throw 'Missing .env. Copy .env.example to .env and set GOOGLE_MAPS_API_KEY.'
}

$settings = Get-Content $envFile -Raw | ConvertFrom-StringData
$androidMapsKey = $settings['GOOGLE_MAPS_API_KEY']
if ([string]::IsNullOrWhiteSpace($androidMapsKey)) {
  throw 'Set GOOGLE_MAPS_API_KEY in .env before running Flutter.'
}

$mapsKey = $androidMapsKey
if ($Web) {
  $mapsKey = $settings['GOOGLE_MAPS_WEB_API_KEY']
  if ([string]::IsNullOrWhiteSpace($mapsKey)) {
    throw 'Set GOOGLE_MAPS_WEB_API_KEY in .env before running Flutter Web.'
  }
  & (Join-Path $PSScriptRoot 'prepare_web_maps.ps1')
}
& (Join-Path $PSScriptRoot 'prepare_flutter_env.ps1') -Web:$Web
$env:GOOGLE_MAPS_API_KEY = $mapsKey
Set-Location $repoRoot
$exitCode = 1
try {
  if ($Web) {
    if ($Action -eq 'build') {
      & flutter build web
    } else {
      & flutter run -d $Device "--web-port=$WebPort"
    }
  } elseif ($Action -eq 'build') {
    & flutter build apk
  } else {
    & flutter run
  }
  $exitCode = $LASTEXITCODE
} finally {
  if ($Web) {
    & (Join-Path $PSScriptRoot 'prepare_web_maps.ps1') -Clean
  }
}
exit $exitCode
