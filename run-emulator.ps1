$ErrorActionPreference = 'Stop'
$toolRoot = 'D:\MuzzleTools'
$sdk = Join-Path $toolRoot 'android'
$env:ANDROID_HOME = $sdk
$env:ANDROID_SDK_ROOT = $sdk
$env:ANDROID_AVD_HOME = Join-Path $toolRoot 'avd'
$java = Get-ChildItem -LiteralPath (Join-Path $toolRoot 'jdk17') -Directory |
    Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'bin\java.exe') } |
    Select-Object -First 1
$env:JAVA_HOME = $java.FullName
$env:PATH = "$env:JAVA_HOME\bin;$sdk\platform-tools;$sdk\emulator;$env:PATH"

$emulator = Join-Path $sdk 'emulator\emulator.exe'
$adb = Join-Path $sdk 'platform-tools\adb.exe'
$apk = Join-Path $PSScriptRoot 'release\AavinAnimalID.apk'
$avdName = 'AavinMVP'
$serial = 'emulator-5584'
$avdConfig = Join-Path $env:ANDROID_AVD_HOME "$avdName.avd\config.ini"

if (!(Test-Path -LiteralPath $apk)) {
    throw 'AavinAnimalID.apk is missing. Run build-android.ps1 first.'
}

if (!(Test-Path -LiteralPath $avdConfig)) {
    $avdManager = Join-Path $sdk 'cmdline-tools\latest\bin\avdmanager.bat'
    'no' | & $avdManager create avd --name $avdName --package 'system-images;android-30;default;x86_64' --device pixel_4 --path (Join-Path $env:ANDROID_AVD_HOME "$avdName.avd")
    if ($LASTEXITCODE -ne 0) { throw 'Could not create the Aavin Android virtual device.' }
    $config = Get-Content -Raw -LiteralPath $avdConfig
    $settings = @{
        'hw.lcd.width' = '720'
        'hw.lcd.height' = '1280'
        'hw.lcd.density' = '320'
        'hw.ramSize' = '2048'
        'hw.cpu.ncore' = '2'
    }
    foreach ($entry in $settings.GetEnumerator()) {
        $pattern = '(?m)^' + [regex]::Escape($entry.Key) + '=.*$'
        if ($config -match $pattern) {
            $config = $config -replace $pattern, "$($entry.Key)=$($entry.Value)"
        } else {
            $config += "`n$($entry.Key)=$($entry.Value)`n"
        }
    }
    Set-Content -LiteralPath $avdConfig -Value $config
}

& $adb start-server
if (!((& $adb devices) -match "^$serial\s")) {
    $process = Start-Process -FilePath $emulator -ArgumentList @(
        '-avd', $avdName, '-port', '5584', '-no-snapshot', '-no-boot-anim',
        '-no-audio', '-gpu', 'host', '-feature', '-Vulkan', '-memory', '2048',
        '-cores', '2'
    ) -WindowStyle Normal -PassThru -RedirectStandardOutput (Join-Path $toolRoot 'aavin-emulator.stdout.log') -RedirectStandardError (Join-Path $toolRoot 'aavin-emulator.stderr.log')
    Write-Host "Android emulator is starting (PID $($process.Id))."
}

for ($attempt = 0; $attempt -lt 120; $attempt++) {
    if ((& $adb devices) -match "^$serial\s+device$") {
        $booted = (& $adb -s $serial shell getprop sys.boot_completed).Trim()
        if ($booted -eq '1') { break }
    }
    if ($attempt -eq 119) { throw 'Android did not finish booting. See the emulator log in D:\MuzzleTools.' }
    Start-Sleep -Seconds 2
}

$runningAvd = & $adb -s $serial emu avd name
if ($runningAvd -notcontains $avdName) { throw 'The selected emulator is not the Aavin virtual device.' }

& $adb -s $serial install -r $apk
if ($LASTEXITCODE -ne 0) { throw 'APK installation failed.' }
& $adb -s $serial shell input keyevent KEYCODE_WAKEUP
& $adb -s $serial shell wm dismiss-keyguard
& $adb -s $serial shell am start -W -n 'in.aavin.animalid/.MainActivity'
if ($LASTEXITCODE -ne 0) { throw 'Aavin Animal ID could not be opened.' }
Write-Host 'Aavin Animal ID is running in the Android emulator.'
