param(
    [ValidateSet('run', 'build')]
    [string]$Action = 'run',
    [switch]$Reviewer,
    [string]$DeviceId = ''
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$configName = if ($Reviewer) { '.env.reviewer.json' } else { '.env.local.json' }
$configPath = Join-Path $projectRoot "supabase/$configName"
if (-not (Test-Path -LiteralPath $configPath)) {
    throw "Missing public Supabase configuration file: $configName"
}
$config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
$key = if ($config.SUPABASE_PUBLISHABLE_KEY) {
    $config.SUPABASE_PUBLISHABLE_KEY
} else {
    $config.SUPABASE_ANON_KEY
}
[Uri]$url = $null
if (-not [Uri]::TryCreate($config.SUPABASE_URL, [UriKind]::Absolute, [ref]$url) -or
    ($url.Scheme -ne 'https' -and -not ($url.Scheme -eq 'http' -and $url.IsLoopback)) -or
    [string]::IsNullOrWhiteSpace($key)) {
    throw 'Set SUPABASE_URL and a public SUPABASE_PUBLISHABLE_KEY or SUPABASE_ANON_KEY.'
}
if ($Reviewer -and $Action -eq 'build') {
    throw 'Use the local public configuration for release builds.'
}
Push-Location $projectRoot
try {
    $define = "--dart-define-from-file=supabase/$configName"
    if ($Action -eq 'build') {
        & flutter build apk --release $define
    } else {
        if (-not $DeviceId) {
            $devices = & flutter devices --machine | ConvertFrom-Json
            $androidDevices = @($devices | Where-Object { $_.targetPlatform -like 'android-*' })
            if ($androidDevices.Count -ne 1) {
                throw 'Connect one Android device or specify -DeviceId.'
            }
            $DeviceId = $androidDevices[0].id
        }
        & flutter run -d $DeviceId $define
    }
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
    Pop-Location
}
