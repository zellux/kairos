# OPT-043: RGB565 for opaque Kairos UI windows

- Type: UI graphics memory candidate.
- Status: adopted; device format/memory/raster and final virtual navigation passed; physical review deferred.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `bfc3ddd` branding and `c30a133` catalog reuse; format change is in the accompanying commit.

## Change

Kairos's full-screen home and its full-screen session overlay draw an opaque white background. The candidate explicitly requests RGB565 for those two windows instead of the default opaque RGB8888 allocation. WeRead's app surfaces, the legacy WeRead-profile overlay, SurfaceFlinger's composition target and the physical framebuffer format are unchanged. The private gralloc already supports RGB565 allocation/import/software rendering.

At 1272 by 1696 with the existing 8-pixel row alignment, one 32-bit window buffer is 8,629,248 bytes and one 16-bit buffer is 4,314,624 bytes. The expected saving is 4,314,624 bytes per matching window buffer. Buffer count, accepted format, mapping lifetime and resident/PSS effects must be measured rather than inferred from that arithmetic. This is not a reduction of the cgroup limit or host reserve.

## Conditions and metrics

The control kit is the same branded/recycled-list UI using default opaque buffers, retained privately under `kairos-ui-20261029/rgb8888/`. The candidate changes only the two format requests. Record APK/jar identity, guest budget, actual layer format, unique gralloc mappings/backing sizes and process PSS at the same home/menu stages. Keep whole-cgroup peak, mapped bytes, resident pages and proportional memory distinct.

Compare private virtual composites for geometry, labels, line art and quantization changes. RGB565 can change anti-aliased edge colors; do not require byte-identical screenshots or assume a request was honored. Verify app selection, return, menu continue/exit, normal recovery and zero physical frames. Reading app content must retain its own existing rendering path.

## Results

| Check | Result |
|---|---|
| Formula from existing gralloc stride/format support | Expected per-buffer size calculated; not an empirical saving |
| Android candidate build | Kairos and kindle_reader_controls passed in 17 s |
| Actual format/memory/raster comparison | Pending |

## Conclusion and limits

No measured memory or latency improvement is claimed yet. If Android ignores the format, quality changes extend beyond acceptable quantization, or navigation/recovery regresses, retain the RGB8888 control. Physical panel review remains deferred at the owner's request.

## Reproduction and rollback

Build Kairos and kindle_reader_controls, package/verify the runtime kit, and update only while stopped. Profile the retained RGB8888 kit and RGB565 candidate through the same bounded headless home/menu sequence. Restore the retained control kit while stopped to roll back; no user data, signed app, boot image or AOT replacement is involved.

## Evidence

Raw private maps, dumps and virtual images remain under ignored android/private/. Anonymous stage measurements and the final adoption decision will be appended after actual device comparison.

## Device comparison, 2026-10-29

The retained RGB8888 control (session `Bya0w2`) and format-only RGB565 candidate (`GkErOd`) each completed the same initial home, three Settings/home round trips, returned home, open menu and closed menu sequence at 384 MiB. Both stopped normally, released session locks, restored power and recorded zero OOM kills; physical frames stayed zero and host input was absent. The accepted ART SHA-256 remained `2ae4f02ffb26373255a6c8074881a56316dbaff2b7956bc2c1b8a49d99a69a19`.

| Producer allocation | RGB8888 control | RGB565 candidate | Measured reduction |
|---|---:|---:|---:|
| Home, two unique backings | 17,258,496 bytes | 8,629,248 bytes | 8,629,248 bytes (50%) |
| Open menu, one unique backing | 8,629,248 bytes | 4,314,624 bytes | 4,314,624 bytes (50%) |
| Combined home + menu | 25,887,744 bytes | 12,943,872 bytes | 12,943,872 bytes (12.344 MiB) |

SurfaceFlinger confirms the home and controls layers changed from format 2 (RGBX_8888) to format 4 (RGB_565), with 1272 by 1696 buffers and stride 1272. FD metadata supplies exact logical backing sizes; smaps supplies page-rounded mapped, resident and proportional values. The two producer sets have disjoint device/inode keys. SurfaceFlinger imports those same buffers: its mappings are reported separately and **must not be added again as new capacity**. Unrelated retained system layers vary between boots; no decrease in total SurfaceFlinger backing capacity is claimed.

Initial launcher PSS was 21,692 versus 17,162 KiB; returned-home PSS was 22,546 versus 18,339 KiB. The launcher's gralloc PSS was 8,428 versus 4,216 KiB at every stage. Menu controls gralloc PSS was 4,214 versus 2,108 KiB. All graphics SwapPss values were zero. Process PSS is a single observation per stage, depends on sharing and other allocations, and is not the exact logical-capacity saving above. Both whole-cgroup peaks reached 402,653,184 bytes (384 MiB); failcnt was 933 versus 1,594, with zero OOM kills in either run. Thus this trial demonstrates smaller UI buffers, **not** reduced whole-runtime peak or improved startup latency. The memory budget and host reserve remain unchanged.

All four 1272 by 1696 private virtual composites were compared. Home/returned/closed images each differed at 6,855 pixels, mean absolute channel error 0.008341/255, maximum 8/255, with 18 binary threshold mismatches at 128. The menu differed at 8,738 pixels, mean 0.012985/255, maximum 8/255, with 25 threshold mismatches. Inspection confirms matching geometry, labels, line art and button placement; differences are confined to quantized antialiased edges. No screenshot is checked in.

| Cohort identity | Kairos APK SHA-256 | Controls jar SHA-256 |
|---|---|---|
| RGB8888 | `016a69b6ba2917ea77bc171f35cd08db0e39fc85f5bd2fc2723658f1691df758` | `e47f455c5ca940b44cd7f464d8e40f0d0d62f22d57007f24aa046440f38b17f7` |
| RGB565 | `e68ff032669fd5103893b377f050db1ad44611e2747abd738c15460541e8f7bc` | `a460f90ec754d4f318d555d56a0cb8e71bd4e37273ffa3287713d9e2fcfab2d3` |

Anonymous stage data is in [043-kairos-ui-memory.tsv](data/043-kairos-ui-memory.tsv). Reproduce with `android-ui-profile.sh --headless COHORT` and `python3 android/ui-memory.py PRIVATE_PROFILE_DIRECTORY`. The driver uses a unique reader state root, an independent expiry, lease/init identity checks and cgroup-charged helpers. It never exposes physical input. Five parser tests cover missing/contradictory sizes, incomplete data and shared aliases. The baseline probe `IsAlJU` failed a SurfaceFlinger PID lookup and recovered; the completed old-layout baseline `xNZ2lU` lacks usable FD sizes because Android's stat has no -L. Its mapped-only data explicitly leaves requested capacity unknown. The corrected matched cohorts use host BusyBox metadata-only stat through the owned guest proc namespace.

Raw archives, maps, virtual images and both matched kits remain in ignored `android/private/kairos-ui-20261029/`. These profiles also retain an existing early-boot BatteryStats warning about unavailable kernel wakelock sources and its error-reporting failure; neither cohort had a fatal application exception. Physical panel review remains deferred. Final navigation/fixture results and adoption follow separately.

## Final adoption and release

The candidate is adopted after actual package-event, recycled-row, background-trim and final WeRead/menu navigation checks. Final trial `ui-profile-final-navigation.WBPaqW` shows actual reader content after Continue, the byte-identical returned home and successful menu exit with one guest instance and normal native recovery. Its first reader capture still showed loading; that partial frame is preserved and excluded from content/timing claims. The hidden launcher received level=80 trim and was reclaimed; the return safely recreated it. Peak remained 384 MiB with failcnt 16,829 and zero OOM kills, so the buffer saving does not remove heavy-reader memory pressure.

The new runtime/host packages and checksums are listed in [the current launcher release](../kairos-launcher.md). All 38/49 entries verify, accepted ART/boot/AOT and user data are preserved, and the new native icon/owned Scriptlet is installed. Native processes and power 0 were confirmed after the final stopped-state audit. The controls menu was opened through its root diagnostic property; physical gestures, Library thumbnail appearance and panel/sleep acceptance remain deferred. No physical screen or touch was acquired in these trials.
