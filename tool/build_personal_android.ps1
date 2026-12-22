param(
    [int]$BuildNumber = 0,
    [string]$ReleaseTag = '',
    [switch]$PreviewTest,
    [switch]$SkipPubGet
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$spec = Get-Content (Join-Path $projectRoot 'pubspec.yaml') -Raw
if ($spec.Contains('build_assets: false') -or ([regex]::Matches($spec, 'build_assets: true')).Count -ne 2) {
    throw 'Enable both production asset hooks before building.'
}
$versionMatch = [regex]::Match($spec, '(?m)^version:\s+(\d+\.\d+\.\d+)\+(\d+)')
if (-not $versionMatch.Success) { throw 'pubspec.yaml must declare a version and build number.' }
$baseVersion = $versionMatch.Groups[1].Value
if ($BuildNumber -eq 0) { $BuildNumber = [int]$versionMatch.Groups[2].Value }
if ($BuildNumber -le 0) { throw 'BuildNumber must be positive.' }
if (-not $ReleaseTag) {
    $ReleaseTag = if ($PreviewTest) { "v$baseVersion-preview.1" } else { "v$baseVersion-personal.1" }
}
if (-not $PreviewTest -and $ReleaseTag -notmatch ('^v' + [regex]::Escape($baseVersion) + '-personal\.\d+$')) {
    throw 'ReleaseTag must match the version in pubspec.yaml and use a personal revision.'
}
$disableUpdates = if ($PreviewTest) { 'true' } else { 'false' }
$projectArg = if ($PreviewTest) { 'previewTest=true' } else { 'flagTest=true' }

Push-Location $projectRoot
try {
    if (-not $SkipPubGet) {
        flutter pub get
        if ($LASTEXITCODE -ne 0) { throw 'Dependency resolution failed.' }
    }
    $registrant = Join-Path $projectRoot 'android\app\src\main\java\io\flutter\plugins\GeneratedPluginRegistrant.java'
    if (Test-Path -LiteralPath $registrant) {
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        $content = [System.IO.File]::ReadAllText($registrant).TrimStart([char]0xFEFF)
        $cleaned = [regex]::Replace($content, '(?s)\s*try \{\s*flutterEngine\.getPlugins\(\)\.add\(new dev\.flutter\.plugins\.integration_test\.IntegrationTestPlugin\(\)\);\s*\} catch \(Exception e\) \{\s*Log\.e\(TAG, "Error registering plugin integration_test,[^"]+", e\);\s*\}', '')
        if ($cleaned -ne $content) {
            [System.IO.File]::WriteAllText($registrant, $cleaned, $utf8NoBom)
        }
    }
    flutter build apk --release --split-per-abi --target-platform android-arm64 --build-number=$BuildNumber --dart-define=APP_ENV=stable --dart-define=DISABLE_APP_UPDATES=$disableUpdates --dart-define=UPDATE_REPOSITORY=aoi-soiin/FlClash-Personal --dart-define=RELEASE_TAG=$ReleaseTag --android-project-arg=$projectArg --android-project-arg=kotlin.incremental=false --no-pub
    if ($LASTEXITCODE -ne 0) { throw 'Android APK build failed.' }
} finally {
    Pop-Location
}
