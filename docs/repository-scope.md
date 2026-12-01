# Repository scope

The supported route is an Android environment on Kindle, with Kairos as its small launcher and application manager. The original signed Android applications provide authentication, content, reading and synchronization. This repository does not maintain a separate WeRead protocol/content client.

## Retired native experiment

The project adopted the Android route on 2026-10-29 and removed the separate native WeRead client. The retired experiment included desktop login and network probes, an ARMv7 client, pagination and display experiments, and their own build scripts and tests. Local experiment data, credentials, caches, build outputs, and diagnostics are outside the source distribution.

## Retained Android work

The C/C++ graphics HAL, container bootstrap, loop-I/O helper and input probes under `android/device/` are Android hardware integration, not the retired application. The Java launcher, manager and controls remain. The scripts under `android/kindle/` provide indispensable native launch, touch/display ownership, sleep/wake and ordered recovery around the Android environment. AOSP's `frameworks/native` patches are also unrelated to the abandoned WeRead client.

The early Binder/device PoC and initial bring-up notes remain preserved in Git history. Current usage starts from the root README, prebuilt install guide, and app-manager guide.
