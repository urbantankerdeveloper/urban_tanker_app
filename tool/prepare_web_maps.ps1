param(
  [switch] $Clean
)

$repoRoot = Split-Path -Parent $PSScriptRoot
$webKeyScript = Join-Path $repoRoot 'web\maps_api_key.js'
if ($Clean) {
  if (Test-Path $webKeyScript) {
    Remove-Item -LiteralPath $webKeyScript
  }
  return
}

$envFile = Join-Path $repoRoot '.env'
if (-not (Test-Path $envFile)) {
  throw 'Missing .env. Copy .env.example to .env and set GOOGLE_MAPS_WEB_API_KEY.'
}

$settings = Get-Content $envFile -Raw | ConvertFrom-StringData
$mapsKey = $settings['GOOGLE_MAPS_WEB_API_KEY']
if ([string]::IsNullOrWhiteSpace($mapsKey)) {
  throw 'Set GOOGLE_MAPS_WEB_API_KEY in .env before running Flutter Web.'
}

$encodedKey = [Uri]::EscapeDataString($mapsKey)
$scriptContent = "document.write('<script src=""https://maps.googleapis.com/maps/api/js?key=$encodedKey""><\/script>');"
[System.IO.File]::WriteAllText(
  $webKeyScript,
  $scriptContent,
  [System.Text.UTF8Encoding]::new($false)
)
