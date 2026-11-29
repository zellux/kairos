# OPT-045: Match the native WeRead cover layout

- Type: native Library visual correction.
- Status: installed; local reference comparison and native file/catalog verification passed, owner-visible comparison pending.
- Date: 2026-10-29, America/Los_Angeles.

## Problem and change

After confirming the new logo appeared, the owner reported that its proportions looked wrong beside WeRead. Both source PNGs were already 300 by 400 pixels. The difference was their visual footprint: WeRead has a portrait frame and a bottom name, while the first Kairos cover had only a centered, nearly square mark. Its nonwhite bounds were (35,79)–(253,322), versus WeRead's (10,10)–(290,390).

The native cover now follows the WeRead reference: a 10-pixel outer margin, rounded portrait frame, centered illustration and bottom Kairos caption. The folded-page mark scales uniformly into a 208-pixel-high illustration area; its horizontal/vertical proportions are preserved. The canonical 96 by 96 logo and Android VectorDrawable are unchanged. This is a host-only cover export; it adds no Android runtime assets, layout code or memory allocation.

## Verification

- Native PNG remains 300 by 400, white RGB.
- Both covers' strong-ink bounds at threshold 128 are (10,10)–(290,390), giving matching 280 by 380 portrait footprints.
- The illustration transform uses the same scale on both axes (208/76); no independent width/height stretch is applied.
- The side-by-side native reference and adjusted cover were rendered and visually inspected locally.
- Export --check and the real 50-file host manifest pass; the versioned Icon header resolves to the packaged PNG bytes.
- Pillow 10.1 or newer supplies the bundled scalable caption font; verification used Pillow 12.3.0. The native SVG uses a generic sans-serif caption, so its font rasterization may vary by viewer; the shipped PNG is fixed.

The exporter automatically gives these changed PNG bytes a new cover path under OPT-044. Android and the accepted reading runtime need no rebuild or restart. The owner-visible Library comparison remains distinct from the local asset preview.

## Evidence and rollback

Private before/after comparisons and packages are in ignored android/private/kairos-logo-ratio-20261029/. Restore the prior host package and republish the owned Kairos Scriptlet to roll back. The prior frameless PNG and its measurements remain recorded in OPT-042/044 and Git history.

## Installed result

The 65,785-byte host package (source through 7cf087d) has SHA-256 e8cfe0d9450b67a851eeb1c91be897a57c86fb3e048c4016311b301084f97fdd. Its 50 installed manifest entries verify. The owned Scriptlet and native catalog both resolve to /mnt/us/android/kairos-icon-14085c138a41b3f0.png; its verified PNG SHA-256 is 14085c138a41b3f0f71aca0bba3b27269d9b4d6af8e0ebf2d260e9a16d874863. The unchanged runtime and new host package/checksums are retained in the clean package-only directory android/private/kairos-cover-layout-release-20261029/.

The normal in-place owned-entry update refreshed the catalog without extra scanner requests. Android remained stopped; the deployment trap restored the original power setting. The actual Library appearance is for the owner to review; no native framebuffer was captured and no screen/touch session was started.
