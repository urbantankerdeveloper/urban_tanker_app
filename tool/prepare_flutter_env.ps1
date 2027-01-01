param(
  [switch] $Web
)

$repoRoot = Split-Path -Parent $PSScriptRoot
$envFile = Join-Path $repoRoot '.env'
if (-not (Test-Path $envFile)) {
  throw 'Missing .env. Copy .env.example to .env and set the client configuration.'
}

$settings = Get-Content $envFile -Raw | ConvertFrom-StringData
$mapsKey = if ($Web) {
  $settings['GOOGLE_MAPS_WEB_API_KEY']
} else {
  $settings['GOOGLE_MAPS_API_KEY']
}
$runtimeEnvPath = Join-Path $repoRoot 'assets\config\runtime.env'

$values = @(
  "APP_ENV=$($settings['APP_ENV'])"
  "API_BASE_URL=$($settings['API_BASE_URL'])"
  "SOCKET_BASE_URL=$($settings['SOCKET_BASE_URL'])"
  "GOOGLE_MAPS_API_KEY=$mapsKey"
  "OSM_TILE_URL=$($settings['OSM_TILE_URL'])"
  "ONESIGNAL_APP_ID=$($settings['ONESIGNAL_APP_ID'])"
  "MOCK_AUTH=$($settings['MOCK_AUTH'])"
)

$utf8WithoutBom = [System.Text.UTF8Encoding]::new($false)
[System.IO.File]::WriteAllLines($runtimeEnvPath, $values, $utf8WithoutBom)
