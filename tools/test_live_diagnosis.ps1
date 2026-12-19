param([switch]$AllowProductionTest)

if (-not $AllowProductionTest) {
    throw 'This test uploads a public photo and creates a diagnosis in the configured project. Pass -AllowProductionTest to proceed.'
}
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$config = Get-Content -LiteralPath (Join-Path $root 'supabase/.env.reviewer.json') -Raw | ConvertFrom-Json
$key = if ($config.SUPABASE_PUBLISHABLE_KEY) { $config.SUPABASE_PUBLISHABLE_KEY } else { $config.SUPABASE_ANON_KEY }
$loginSource = Get-Content -LiteralPath (Join-Path $root 'lib/features/auth/presentation/login_screen.dart') -Raw
$match = [regex]::Match($loginSource, "(?m)^\s*\('demo\.farmer', '([^']+)'")
if (-not $match.Success -or -not $config.AGRI_DEMO_PASSWORD) {
    throw 'An existing reviewer farmer account and its configured password are required.'
}
$base = ([string]$config.SUPABASE_URL).TrimEnd('/')
$photo = Join-Path $root 'test/fixtures/wheat_leaf.jpg'
$stage = 'sign-in'
try {
    $loginRequest = @{
        Method = 'Post'; Uri = "$base/auth/v1/token?grant_type=password"
        Headers = @{ apikey = $key }; ContentType = 'application/json'
        Body = (@{ email = $match.Groups[1].Value; password = $config.AGRI_DEMO_PASSWORD } | ConvertTo-Json)
    }
    $session = Invoke-RestMethod @loginRequest
    $headers = @{ apikey = $key; Authorization = "Bearer $($session.access_token)" }
    $path = "$($session.user.id)/test-$([guid]::NewGuid()).jpg"
    $stage = 'photo upload'
    Invoke-RestMethod -Method Post -Uri "$base/storage/v1/object/leaf-images/$path" -Headers $headers -ContentType 'image/jpeg' -InFile $photo | Out-Null
    $stage = 'diagnosis'
    $diagnosisRequest = @{
        Method = 'Post'; Uri = "$base/functions/v1/diagnose-crop"
        Headers = $headers; ContentType = 'application/json'
        Body = (@{ image_path = $path; progress_id = [guid]::NewGuid().ToString(); crop_type = 'wheat'; crop_id = $null } | ConvertTo-Json)
    }
    $result = Invoke-RestMethod @diagnosisRequest
    if ($result.rejected) { throw 'Photo rejected by diagnosis service.' }
    if (-not $result.id -or $null -eq $result.predictions) { throw 'Structured diagnosis missing.' }
    $stage = 'history read'
    $history = @(Invoke-RestMethod -Method Get -Uri "$base/rest/v1/diagnoses?id=eq.$($result.id)&select=id,ai_result" -Headers $headers)
    if ($history.Count -ne 1 -or -not $history[0].ai_result) { throw 'Saved diagnosis was not readable.' }
    Write-Output 'Live diagnosis returned structured predictions and was readable from history.'
} catch {
    $status = $_.Exception.Response.StatusCode
    throw "Live test failed during $stage. HTTP status: $status. No existing records were modified."
}
