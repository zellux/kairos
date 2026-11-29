# OPT-080: Allocate eligible opaque reader windows in RGB565

- Type: application window-buffer footprint; accepted managed-reader default.
- Status: Corrected device allocation/page/menu checks and owner physical acceptance pass; reader backing capacity halves; default on with an explicit off override.
- Date: 2026-10-30, America/Los_Angeles.

The property sys.kindle.reader_rgb565 must equal 1 to enable conversion. It was off throughout baseline trials; the managed bootstrap now enables it after the physical acceptance recorded below. WindowManager resolves the installed user-0 WeRead UID before taking its window lock. Conversion requires both that UID and the exact package name. A client-supplied package attribute alone cannot select another application's windows.

The selector accepts only base/application windows requested as OPAQUE or RGBX_8888, with software rendering and all four surface insets zero. RGBA, transparent/translucent windows, hardware acceleration, starting/sub/system/control windows, other packages, UID mismatches and nonzero insets retain their requested formats. RGBA windows are deliberately preserved even when their current pixels appear opaque. If the actual reader requests only excluded formats, the correct outcome is no conversion and no claimed saving.

Selection occurs before WindowManager copies relayout attributes and creates/reconfigures the surface. Repeated client relayouts therefore store the same effective format, avoiding format-change churn. SurfaceControl/BufferQueue receive the actual allocation format; this does not relabel existing RGBA memory in SurfaceFlinger. The app's software Canvas consumes the returned surface/buffer format. A numeric transition marker identifies eligible allocation selection without logging titles or reading content.

The pure production selector is compiled against constants from the actual target framework classes, then executed with assertions under JDK 8. It verifies eligible formats/types and every exclusion above without mock Android API values. Android services compiles successfully in 46 s; an explicit four-edge inset correction is included in the final successful rebuild. The accepted services.jar SHA-256 268f32d919e705200e2c0b6508aec046f7b158a6617390dcda03bcb9070374da was preserved. Private checks/builds/artifact metadata are in android/private/reader-rgb565-20261030/.

Device acceptance must verify actual selected formats, unique gralloc backing allocations, page content/restoration and alpha-bearing menus, with independent off/on sessions on identical binaries. Smaller eligible buffers can reduce their memory footprint; no allocation or latency reduction has been measured yet. This patch does not change the final compositor/framebuffer format, so halving the e-ink diff cost cannot be inferred. OPT-079 found no gralloc-attributed main-thread faults in its first-turn sample, which also limits any direct fault-based speed claim. Physical text/cover/color quality requires a later observed screen check before enabling the property by default.

Final trial services.jar: 3114674 bytes; SHA-256 `ef981540f11397db209a9cbe3ce865d2f8c7bea4768c4a000e910f3d156e9ba6`.

The explicit ANDROID_READER_RGB565=0/1 session control and pre-zygote ordering are checked with the shared 25-case bootstrap suite; see OPT-078. Its default is 0. The runtime must still prove allocation selection and actual buffer format before a nonzero trial is counted.

The isolated trial runtime has now been installed with all reading defaults off; deployment, hashes and common regression checks are recorded in [the runtime checkpoint](runtime-checkpoint-20261030.md). Device off/on acceptance remains separate from successful installation.

## First device trial: conservative selector made no conversion

Both virtual off/on page cycles and the enabled pull-down-menu/return check passed, but the expected allocation marker was absent. SurfaceFlinger kept the reader in format 1 (RGBA8888) in both runs; mapped reader backing capacity stayed 17,258,496 bytes across two buffers. This is a no-eligible-allocation result, not a memory optimization. Preserve the complete numeric profile in data/080-initial-allocation-summary.tsv and private rgb-initial/rgb-trial.1fvGHP/ under memory-trials-20261030/.

A separate bounded read-only window diagnostic found a base-application reader window, OPAQUE requested format, flags 0x81810500 including FLAG_HARDWARE_ACCELERATED, and ro.kindle.software_ui=true. The fixed product makes ThreadedRenderer unavailable, but the client retains its requested hardware flag. WindowStateAnimator consequently forces a translucent allocation, and the original conservative selector excludes it. No RGBA-requested window is being inferred opaque from its current pixels.

The corrected selector admits that hardware-request flag only when the product explicitly enforces the software-only backend. For an otherwise eligible OPAQUE/RGBX conversion, it clears just that server-side hardware flag before storing the effective attributes and allocating RGB565; all other flags survive. Actual hardware-capable paths, RGBA/translucent requests, insets and other UID/package/window exclusions remain unchanged. The target-framework Java test now verifies both effective software selection and exact flag preservation. Services rebuild succeeds in 39 s; SHA-256 b9f3685f355c5adeebb7effc6b3c374b784df551100f06099a8a8eb7e47c884d. A new off/on device trial is still required.

## Other memory observations from the unchanged-format trial

Before page input, the independent controls VM had about 7,397–7,972 KiB PSS and Kairos about 6,298–7,089 KiB PSS. Kairos had zero mapped gralloc backings while WeRead was in front in both before/after snapshots. Its inactive window buffers are already released; killing the launcher cannot be credited with recovering those buffers again. Moving controls into an ordinary launcher process would also have to preserve its privileged input/power/cancellation duties and lifetime if the launcher is killed; it is not just a class move.

SurfaceFlinger retained ten mapped backings, about 73.3 MB requested capacity and 41 MB PSS. One is the 2880×2560 ImageWallpaper surface. These are different metrics, and app/SF aliases must not be added as separate allocations. The oversized wallpaper is a more specific future memory target than removing SystemUI, whose keyguard/other dependencies remain. No SystemUI component or wallpaper setting was changed in this trial.

## Corrected allocation device acceptance

A fresh same-binary virtual off/on pair on ART ae998600 / services b9f3685f passed both software page cycles, the enabled menu open/close/body restoration check, expected properties and normal stopped recovery. Both boot/font hints were 0, and no physical frame or host input device was exposed. SurfaceFlinger proves both the reader layer format and actual active buffer are 1 when off and 4 when on, with unchanged 1272×1696 geometry.

| Before page input | Off: RGBA8888 | On: RGB565 |
|---|---:|---:|
| Reader mapped backings | 2 | 2 |
| Reader requested backing bytes | 17,258,496 | 8,629,248 |
| Reader gralloc RSS | 16,856 KiB | 8,432 KiB |
| Reader gralloc PSS | 8,428 KiB | 4,216 KiB |
| SF mapped backings | 11 | 11 |
| SF requested backing bytes | 81,907,808 | 73,278,560 |

The two reader buffers' requested capacity falls exactly 50%, saving 8,629,248 bytes (about 8.23 MiB). App/SF share those buffers; their savings must not be added twice. Page alignment explains the small difference between exact bytes and mapped KiB. Total app PSS was 96,717 / 94,831 KiB and total SF PSS 44,416 / 40,287 KiB; other resident working sets vary, so this is not a claim that whole-app memory or all compositor memory halves.

Private software preview inspection finds clear body text, identical geometry and a normal menu. The same initial body images differ only slightly: mean absolute RGB-channel differences are 0.1655 / 0.1169 / 0.1655 on an 8-bit scale, maxima 7 / 5 / 7. Both modes return to their own exact pre-turn body. The session menu remains format 2 (RGBX8888); SystemUI's alpha-capable status/flash layers remain format 1. The final framebuffer/composite format is unchanged. This verifies buffer metadata and this software sample, not Colorsoft panel/cover quality for every app screen.

Full numeric data: data/080-effective-allocation-summary.tsv, data/080-rgb565-page-counters.tsv and data/080-rgb565-body-difference.tsv. Raw maps, input/composition logs and compressed reading/menu captures remain private in memory-trials-fixed-20261030/rgb-verified/rgb-fixed.u14T1n/. The pair is a functional/memory experiment, not a page-speed distribution. RGB565 stays default 0 until observed physical text/cover acceptance; no release/version bump or APK modification is required to retain the opt-in candidate.

## Bounded physical comparison and owner-paced repeat

The owner authorized a physical display/touch comparison. An initial timed pair ran with RGBA for 60 seconds and RGB565 for 120 seconds after reading readiness. The owner requested another attempt rather than accepting that pair. The repeat held RGBA until the owner explicitly requested the switch, then ran RGB565 with a 180-second reading limit. Only the owner supplied page input; there was no scripted physical page turn. Both attempts used the same runtime, fixed 384 MiB container limit, and disabled boot/font advice. Actual candidate reader allocation format 4 was verified. Startup phase records for all four sessions are in [080-physical-phases.tsv](data/080-physical-phases.tsv).

At the switch, the owner reported that the original RGBA mode seemed a little slower than earlier reading. This is not evidence of an RGB565 regression: it was observed before switching formats. The preceding ordinary native reading session had selected 416 MiB under the unchanged automatic memory policy, whereas these controlled comparisons fixed both modes at 384 MiB. That difference and cold-versus-warm page state are possible confounders, not established explanations. The physical sessions contain no instrumented page-latency distribution, so their startup timestamps must not be presented as page-speed measurements.

All four physical sessions reached reading and completed normal stopped recovery. The repeated reference was stopped through the normal controller after the owner's switch request; the candidate completed its bounded session. Recorded power-inhibition values returned to 0. The final recovery check found the container stopped, session locks removed and native interface processes healthy. Owner confirmation of candidate text/cover quality, relative speed and home-screen interaction is still pending; RGB565 therefore remains default 0. No further physical takeover is scheduled.

Only filtered numeric results are archived for the final cohorts. Automatic approval review rejected recursive export of the raw debug directory because it could include reading content. That export was not retried; the raw final-cohort archive remains in the device's private directory. This does not affect the published numeric comparisons or the already verified runtime artifacts.

## Owner acceptance and default adoption

After the owner-paced RGB565 repeat, the owner confirmed normal picture and home-screen interaction, with speed similar to or smoother than the original mode. This accepts the observed text/cover appearance and normal return behavior. The speed response is a subjective observation, not a measured page-latency improvement.

The managed bootstrap now defaults `ANDROID_READER_RGB565` to `1`; `ANDROID_READER_RGB565=0` remains an explicit per-session rollback. The UID/package/window-format eligibility checks remain unchanged, so this does not convert unrelated applications or alpha-bearing windows. Boot/font readahead hints remain default `0`, and automatic memory budgeting is unchanged. Earlier default-off statements above describe the trial sequence before this acceptance.

The bootstrap profile suite verifies the new default before zygote, both disabled advice flags and explicit RGB565 rollback. Deployment and a background default-configuration smoke test are tracked separately from this source adoption. Kairos remains version 0.1 with unchanged Android versionCode.

## Installed default and automatic-memory smoke check

Source adoption `e7b9b85` passes all 28 bootstrap profile tests, shell syntax and whitespace checks. The 57-payload host kit has SHA-256 `afbdf3b0061a0452a2064f14fbd2dee58d06fdbcf92a2e761775f8c07f7e748c`. Comparison against the preceding kit confirms that only `android-reader-boot.sh` and its checksum manifest changed. The boot script SHA-256 is `6d0382f89494183090a58771b6859185e8883ad7bad1ea5850ddd4c264dce222`.

After the owner confirmed normal return to Kindle, installation verified the stopped state, held the request lock, checked both complete manifests and preserved a complete host rollback archive (SHA-256 `dd2c57a440574962b375d652cc168364bd57a29648f111eab9aae6f5af2db3ed`). Installed hashes, shell syntax, native UI health and unchanged power state passed. No runtime image, APK, AOT or userdata was replaced.

One bounded background WeRead startup then used production bootstrap/HOME/poll/reading defaults and automatic memory selection, with no fixed-memory or reading-format override. The budget selected 416 MiB with a 64 MiB host reserve. Both recorded and live properties confirmed boot advice 0, font advice 0 and RGB565 1; the actual reader layer and active buffer were format 4 at 1272×1696. Headless/frame properties were 1/0, physical input was unavailable and no foreground/display/home-UI lock was acquired. WeRead reached application readiness in 41.59 seconds; this is a correctness smoke check of the reader, not a new Kairos startup benchmark or controlled speed comparison.

The run had zero OOM kills and completed normal stop, removed all session locks, passed native UI health and restored the original power-inhibition value 0. Export was restricted to explicit numeric/configuration/checksum files; raw SurfaceFlinger output remained private on the device. Published evidence: [adopted default summary](data/080-adopted-default-summary.tsv) and [startup/recovery phases](data/080-adopted-default-phases.tsv). The accepted ordinary-session configuration is now RGB565 on, boot/font advice off, with automatic memory budgeting retained.
