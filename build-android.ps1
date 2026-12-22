param([switch]$Install, [switch]$Offline)

$ErrorActionPreference = 'Stop'
$toolRoot = 'D:\MuzzleTools'
$flutter = 'C:\flutter\bin\flutter.bat'
$sdk = Join-Path $toolRoot 'android'
$java = Get-ChildItem -LiteralPath (Join-Path $toolRoot 'jdk17') -Directory |
    Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'bin\java.exe') } |
    Select-Object -First 1

if (-not $java -or -not (Test-Path -LiteralPath $flutter)) {
    throw 'Flutter and Java 17 must be installed before building.'
}

$env:JAVA_HOME = $java.FullName
$env:ANDROID_HOME = $sdk
$env:ANDROID_SDK_ROOT = $sdk
$env:PATH = "$env:JAVA_HOME\bin;$sdk\platform-tools;C:\flutter\bin;$env:PATH"
$localMaven = Join-Path $toolRoot 'maven'
$opencv = Join-Path $localMaven 'org\opencv\opencv\4.12.0\opencv-4.12.0.aar'
if ((Test-Path -LiteralPath $opencv) -and
    (Get-FileHash -LiteralPath $opencv -Algorithm SHA1).Hash -eq '73855BF3165A32B5C693B5DA5147A05A8334472C') {
    $env:AAVIN_MAVEN_REPO = $localMaven
}

Push-Location -LiteralPath (Join-Path $PSScriptRoot 'app')
try {
    $pubArgs = @('pub', 'get')
    if ($Offline) { $pubArgs += '--offline' }
    & $flutter @pubArgs
    if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency installation failed.' }
    if ($Offline) {
        Push-Location -LiteralPath 'android'
        try {
            & .\gradlew.bat --offline --console=plain '-Ptarget-platform=android-arm64,android-x64' '-Ptarget=lib/main.dart' assembleDebug
        } finally {
            Pop-Location
        }
    } else {
        & $flutter build apk --debug --target-platform android-arm64,android-x64 --no-pub
    }
    if ($LASTEXITCODE -ne 0) { throw 'Android build failed.' }
    $release = Join-Path $PSScriptRoot 'release'
    New-Item -ItemType Directory -Path $release -Force | Out-Null
    $apk = Join-Path $release 'AavinAnimalID.apk'
    $builtApk = 'build\app\outputs\flutter-apk\app-debug.apk'
    if (!(Test-Path -LiteralPath $builtApk)) {
        $builtApk = 'build\app\outputs\apk\debug\app-debug.apk'
    }
    Copy-Item -LiteralPath $builtApk -Destination $apk -Force
    Write-Host "APK: $apk"
    if ($Install) {
        $adb = Join-Path $sdk 'platform-tools\adb.exe'
        & $adb install -r $apk
        if ($LASTEXITCODE -ne 0) { throw 'Installation failed. Connect an authorized Android device.' }
        & $adb shell am start -n 'in.aavin.animalid/.MainActivity'
        if ($LASTEXITCODE -ne 0) { throw 'The app could not be launched.' }
    }
} finally {
    Pop-Location
}
