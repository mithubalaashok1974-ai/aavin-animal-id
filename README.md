# Aavin Animal ID

Offline cattle registration and muzzle biometric recognition for Android, built with Flutter and OpenCV.

## Use the application

Team members can run the ready-made Android installer from the [project releases](https://github.com/mithubalaashok1974-ai/aavin-animal-id/releases). See [Presentation guide](PRESENTATION.md) for laptop setup and the complete registration and identification walkthrough.

1. Open Animal ID and select **Register animal**.
2. Enter an animal label and add 3–5 separate photographs of the same muzzle. Camera, photo gallery and a bundled public reference collection are available.
3. Place the muzzle inside the adjustable photograph frame. Keep visible ridge and bead texture in the selection.
4. Register the identity. The app checks consistency among the images and checks for an existing identity.
5. Choose **Identify animal**, capture or upload a different photograph, and confirm the muzzle frame. A reliable match opens the registered animal's identity. Ambiguous evidence prompts a recapture.

For a quick offline smoke test, register animal 01 with Reference 1, Reference 2 and Reference 5 from the reference collection. Identify it using Alternate 1. Then scan Alternate 1 from unregistered animal 06 and inspect the verification history.

For an immediately reproducible image-based exercise, use these groups from the bundled reference collection:

| Animal | Registration images | Independent identification images |
| --- | --- | --- |
| 01 | Reference 1–5 | Alternate 1 or 2 |
| 02 | Reference 2–5 | Alternate 1 or 2 |
| 03 | Reference 1–5 | Alternate 1 |
| 04 | Reference 2–5 | Alternate 2 |
| 05 | Reference 1–5 | Alternate 1 |

Leave animals 06–08 unregistered to test unknown-animal rejection. The alternate image for animal 05 that duplicates a registration file has been excluded. These are publicly sourced records for practicing the workflow and do not represent actual Aavin animal registrations.

Using these five enrollment groups, an additional check of nine distinct alternate photographs accepted seven correctly and asked for further evidence on two. All six alternate images from the three unregistered animals were rejected. The individual results are in `ml/five_animal_evaluation.json`.

## Recognition engine

Images are normalized to a common scale and local contrast is enhanced. SIFT descriptors capture muzzle texture. A ratio test and RANSAC homography isolate geometrically consistent correspondences. A logistic decision model trained on labeled pairs scores the evidence; acceptance also requires a minimum number of correspondences and a sufficient margin over other registered animals. New cattle can be enrolled on the device without retraining.

The Android implementation operates locally through a Flutter platform channel, with the trained model bundled in the APK and saved records stored in app-private storage. No network service is needed. Use close-up photographs with visible muzzle texture. The adjustable frame is used to guide muzzle localization. The experimental automatic locator was not included because it did not pass validation.

## Evaluation

The final verifier was trained using the original 4,923-image Muzzle-268 archive, with animal-disjoint training and validation sets. 214 identities contributed training pairs and 54 contributed validation pairs. The original archive MD5 matched the publisher's checksum.

The separate Muzzle Cow New Dataset was used for 1:N evaluation. Its 150 provided enrollment images and 60 official test images represent 30 animals. One test file was an exact duplicate of an enrollment image and was excluded. The scores below reflect the same feature matcher and acceptance rules as the Android implementation, evaluated on the remaining 59 images in Python/OpenCV.

| Measure | Result |
| --- | --- |
| Highest-ranked identity correct | 58/59 (98.3%) |
| Correct automatic identification | 46/59 (78.0%) |
| Incorrect automatic identification | 0/59 |
| Known-animal scans rejected for more evidence | 13/59 |
| Unknown-animal trials incorrectly accepted | 0/59 |

Unknown trials remove the true animal from the reference gallery. These results describe this public dataset and its capture conditions. A live field study is needed to establish performance on local cattle, longitudinal changes, and photograph replay attacks.

The recorded metrics and complete training parameters are in `ml/evaluation.json` and `app/assets/recognition.json`.

The repository contains the trained recognition model, bundled reference photographs and a separate set of walkthrough photos in `test-images/`. Building and testing the app can use these assets directly. To repeat model training, download the public datasets listed below and extract their original class folders under `datasets/raw/` as `muzzle268`, `mcnd-train/train` and `mcnd-test/test`, then run `ml/train_recognizer.py` with OpenCV and NumPy installed.

## Data sources and acknowledgments

* Xiong, Y., Li, G. and Erickson, G. (2022), [Beef Cattle Muzzle/Noseprint database for individual identification](https://doi.org/10.5281/zenodo.6324361), CC BY 4.0. Original training archive.
* Wiriasto, G. W., Hartawan, B. and Suksmadana, I. M. B. (2023), [Muzzle Cow New Dataset](https://doi.org/10.5281/zenodo.7988559), CC BY 4.0. Independent evaluation and bundled reference photographs, resized and re-encoded for mobile use.
* Almeida, M. E. G. et al. (2025), [Annotated Cattle Images (ACI) dataset](https://doi.org/10.17632/rzyc5ssvzx.2), CC BY 4.0. A curated 150 image/annotation subset was retrieved for the muzzle-locator experiment; the publisher's 7.4 GiB complete archive is separate.

## Build locally

On this Windows workstation, open PowerShell in the project folder and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\build-android.ps1 -Offline
```

The script saves the debug-signed installer to `release/AavinAnimalID.apk`. The `-Offline` option reuses the installed build dependencies on this workstation. Copy the APK to an Android 7.0 (API 24) or newer ARM64 phone and open the file to install. If the phone is connected by USB with USB debugging authorized, append `-Install` to build, install and launch the app.

To open the already-built app in the Aavin Android emulator on this laptop:

```powershell
powershell -ExecutionPolicy Bypass -File .\run-emulator.ps1
```

The emulator keeps the animal registry between launches. Use the bundled reference image collection to exercise registration and identification without a physical camera.

The Flutter application is in `app/`. On another workstation, configure Flutter, Java 17 and the Android SDK. From `app/`, run `flutter pub get` and `flutter build apk --debug --target-platform android-arm64,android-x64`. Run `flutter analyze` and `flutter test` to check the Dart code, home-screen actions and registry persistence.

The installable Android APK is intended for sideloading on Android. It cannot be installed on an iPhone. Field deployment requires additional access controls, data synchronization, capture provenance and evaluation against real animals.
