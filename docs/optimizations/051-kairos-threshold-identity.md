# OPT-051: Slate-and-gold threshold identity

- Type: shared native/Android brand asset.
- Status: installed B2 vector; export, grayscale, small-size, package and native file/catalog checks pass. Physical color/grayscale appearance pending.
- Date: 2026-10-29, America/Los_Angeles.

## Selection and implementation

After accepting the KOReader-aligned cover size in OPT-050, the owner requested a visually distinct, colorful identity whose monochrome appearance remains usable. Three concept directions were generated, followed by three color variants of the selected threshold. The owner chose B2: slate blue #4E6078 and warm gold #B38539. Brainstorming rasters remain previews; the shipped artwork is a clean, deterministic SVG reconstruction, not a raster embedded in Android.

Four filled shapes form an open doorway with a small golden moment in the gap. No K/book monogram, surrounding app tile, gradient or texture is used. The exporter produces the Android VectorDrawable and native PNG/SVG from one canonical source. The existing controls process resolves the same drawable from Kairos, so its startup/menu needs no new jar or bitmap cache. The native pre-Android waiting page is regenerated from that source. Native Library stays 469 by 716 with the accepted illustration/caption layout. Kairos is version 0.5/code 5; application-management Java logic is unchanged from its accepted 0.4 trial.

## Grayscale and scale checks

The selected colors were rendered locally in color, simulated 16-level gray and an explicit one-ink variant at large size, 48 px and 32 px. The gray simulation uses gamma-encoded RGB weighted by 0.2126/0.7152/0.0722 and rounds to the nearest multiple of 17. It gives primary 102 and accent 136 against white 255. This is a review approximation, not a calibrated Kindle waveform/panel measurement or accessibility-conformance claim.

The first 32 px reconstruction allowed anti-aliased shapes to touch: the gray rendering had three connected ink regions and the one-ink rendering had two. The final paths widen the white gaps slightly while retaining the selected doorway silhouette. At threshold 200 with four-neighbor connectivity and a two-pixel minimum region, the final 32/48 px gray and one-ink renders each retain all four separate regions. This supports the narrow claim that small rasterization keeps those gaps; it does not replace a physical e-ink review. Initial/final diagnostic images and measurements remain private.

Asset export and --check pass. The native waiting page's export check passes with the existing Android Noto Serif font as a private build input. The font is not shipped separately. Final runtime/host archives must verify before deployment, and actual appearance must be distinguished from the generated color/one-ink concept sheets.

A Chinese product name is being discussed separately. No Chinese name or UI translation is selected or inserted by this change; checked-in implementation and records remain English.

## Final candidate verification

The final Android build passed in 17 seconds. The packaged DEX gate verifies 54 defined classes. All 38 runtime and 55 host manifest entries verify locally. Runtime archive SHA-256 is a8ad187c1261a73d5c98e2b52a6014fac36a2c067ecd4a5d4c83d16ca2f5a915; host archive SHA-256 is fccd60b48143b41845bf5de5016f9915972ae113e77e7cabeca7863893175b2e. The accepted ART and controls-jar hashes remain 2ae4f02ffb26373255a6c8074881a56316dbaff2b7956bc2c1b8a49d99a69a19 and bdceb001f73062857c7cd15c3f3eefd92694f7e7c00534e0d27ea0ca044b1691 respectively. The clean package-only directory is android/private/kairos-threshold-20261029/final/. No fixture APKs, app data or raw diagnostic images are packaged.

## Installed result

The stopped-runtime installer verified all 38 runtime files, then all 55 installed host files verified. The owned Kairos Scriptlet was republished with the versioned B2 PNG; the native catalog resolves to that same new path. Android remained stopped, the disposable inbox is empty and original native preventScreenSaver is 0. The signed user applications/data are retained. The native appearance and calibrated panel grayscale remain for owner review; no physical screen/touch session was acquired for this update.
