# Aavin Animal ID presentation guide

## Get the app

Sign in to GitHub with an account that has access to the repository. Open the [MVP release](https://github.com/mithubalaashok1974-ai/aavin-animal-id/releases/tag/v1.0.0-mvp) and download the following files under Assets.

- `AavinAnimalID.apk`
- `Aavin-test-images.zip` (optional, since the APK also contains the reference photograph collection)

The APK includes the recognition model and works offline after installation.

## Run on another laptop

1. Install [Android Studio](https://developer.android.com/studio).
2. Open Device Manager from the welcome screen or Tools menu. Set up a virtual phone, such as a Pixel device, with an Android 11 (API 30) or newer system image for the laptop's processor.
3. Start the virtual device and wait for Android to load.
4. Install the downloaded APK. With one emulator running, open PowerShell in the folder containing the APK and run the commands below. If Android Studio uses a custom SDK location, substitute the appropriate path to `adb.exe`.

```powershell
$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
& $adb devices
& $adb install -r .\AavinAnimalID.apk
& $adb shell am start -n in.aavin.animalid/.MainActivity
```

   See the official [emulator instructions](https://developer.android.com/studio/run/emulator) and [virtual device setup guide](https://developer.android.com/studio/run/managing-avds).

5. The app can also be installed directly on a compatible Android phone. If presenting with a phone, connect or mirror its screen to the laptop.

## Present registration and recognition

1. Open Aavin Animal ID and choose **Register animal**.
2. Enter a sample animal name, such as Ponni, and optional details.
3. Tap **Add photo**, choose **Reference image collection**, and select animal 01, Reference 1. Keep the full muzzle in the frame and tap **Use muzzle image**.
4. Repeat with animal 01, Reference 4 and Reference 5. Register the biometric identity and record the displayed Aavin ID.
5. Return to **Identify animal**, select the reference image collection, and choose animal 01, Alternate 1. This is the primary different-angle test.
6. Compare the returned animal name and ID with the registered record. Repeat with animal 01, Alternate 2.
7. Scan animal 06, Alternate 1, and animal 02, Alternate 1, while these animals are unregistered. The app should reject them or request more evidence.
8. Open the history tab to show the recognition results.

The ZIP contains the same seven photographs with numbered filenames for the gallery-based upload demonstration. Extract it and transfer the JPEGs to the emulator if that workflow is needed.

The evaluation uses public dataset photographs. On the independent set of 59 distinct test images, the recognition engine automatically accepted 46 correctly and rejected 13 for insufficient evidence. There were no incorrect automatic identifications in that evaluation. Fresh local cattle images and live field trials are needed to establish field performance.
