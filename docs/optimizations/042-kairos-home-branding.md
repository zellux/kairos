# OPT-042: Kairos vector identity and home layout

- Type: UI and asset integration.
- Status: adopted; actual virtual home/menu rendering verified, native Library visual acceptance deferred.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: `6485127` canonical asset/export pipeline; home integration is in the accompanying commit.

## Change

Kairos uses a folded page with an open K. A separated corner suggests a page turning or an opening; the silhouette stays monochrome and readable at small sizes. The canonical source is `android/branding/kairos-logo.svg`. The export tool generates the Android VectorDrawable and native Kindle SVG/PNG from the same path data. The native PNG has a white 300 by 400 canvas; the Android UI uses vector resources rather than a full-screen raster logo.

The home integration uses a compact logo/serif-wordmark header, a clear installed-app section, generous row targets and a shorter top-edge gesture hint. The same mark is used for the APK icon and framework starting window. The independent loading/menu overlay loads only this drawable resource from the Kairos APK, without including application code; the old WeRead profile keeps its existing identity. No extra splash Activity or artificial waiting period is introduced. Other apps retain their existing full-screen UI and the pull-down menu.

## Conditions and metrics

The asset source uses only black/white filled paths. The deterministic exporter supports the limited absolute SVG command subset used here and rejects unsupported commands. Pillow is a development-only dependency for the native PNG; no Python/image decoder dependency is added to the Android runtime. Android may cache a small rendered VectorDrawable internally; this is not a claim of zero runtime asset memory.

## Results

| Check | Result |
|---|---|
| Native 300 by 400 PNG | Rendered and visually inspected |
| SVG/VectorDrawable/PNG consistency | Export check passes; canonical path data shared |
| Android home/controls build | Passed in 17 s; APK version 0.2 / code 2; packaged entry-point gate passed, 15 classes |
| Android home rendering/interaction | Pending device availability |

## Conclusion and limits

The identity, exports and home/controls build are ready. Homepage rendering, layout, list interaction and startup-preview behavior still require Android validation. No startup or memory speedup is attributed to the logo itself.

## Reproduction and rollback

Run `python3 android/render-kairos-assets.py` with Pillow installed, then `--check` to verify generated assets. Build Kairos and use the ordinary stopped-runtime/host kit updates for the APK and native icon. Restore the earlier APK/host icon while stopped to roll back; data.img and other apps are unchanged.

## Evidence

The canonical SVG, generated VectorDrawable and native SVG/PNG are checked in. Private Android composites will remain in ignored android/private/.

## Rendered result, 2026-10-29

Actual 1272 by 1696 Android virtual composites from the matched control and RGB565 cohorts show the folded-page K, serif Kairos header, WeRead row, divider and gesture hint with no overlaps or clipped text. The controls menu displays the same mark above Kairos and all three actions. The disposable 15-entry trial additionally verifies a scrollable list, two-line/ellipsized long labels, the correct recycled-row selection and restoration to the original one-app home after fixture removal. These are private guest composites, not native Kindle framebuffer captures.

The asset export check still passes. Home/menu geometry is unchanged between RGB8888 and RGB565; their measured quantization differences and memory effects belong to OPT-043. The framework starting-window resource is packaged but its transient on-device timing has not been separately captured. Native Library icon appearance and physical panel/gesture/sleep acceptance remain deferred. The logo does not claim a startup speed improvement.
