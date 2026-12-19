param(
  [string]$ConfigPath = "supabase/.env.reviewer.json",
  [string]$OutputDirectory = "data_sources/market/pakdatahub"
)
$ErrorActionPreference = "Stop"
$config = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$results = @()
foreach ($crop in @("wheat", "cotton", "maize", "rice", "potato", "sugarcane")) {
  try {
    $uri = "$($config.SUPABASE_URL)/functions/v1/pakdatahub-prices"
    $body = @{ crop = $crop } | ConvertTo-Json
    $response = Invoke-RestMethod -Method Post -Uri $uri -Headers @{ apikey = $config.SUPABASE_ANON_KEY } -ContentType "application/json" -Body $body
    $results += @{ crop = $crop; rows = @($response.rows); retrieved_at = (Get-Date).ToUniversalTime().ToString("o") }
  } catch {
    $results += @{ crop = $crop; error = $_.Exception.Message }
  }
}
$name = "snapshot-{0}.json" -f (Get-Date -Format "yyyyMMdd-HHmmss")
$results | ConvertTo-Json -Depth 15 | Set-Content -LiteralPath (Join-Path $OutputDirectory $name) -Encoding utf8
Write-Output "Saved local review snapshot $name"
