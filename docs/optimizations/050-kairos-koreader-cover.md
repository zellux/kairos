# OPT-050: Align Kairos Library cover with KOReader

- Type: native Library cover layout.
- Status: installed, native catalog verified and owner confirmed the size/white space is coordinated. New color identity concepts are a separate discussion and are not deployed.
- Date: 2026-10-29, America/Los_Angeles.

The owner reported that Kairos still looked different in size and selected KOReader as the reference. The actual installed KOReader Scriptlet icon is 938 by 1432, with a centered mark and substantial white space; Kairos's prior 300 by 400 framed cover had a wider, shorter aspect and nearly edge-to-edge ink. Matching the earlier WeRead asset did not establish consistency with this different reference.

The exporter now uses a 469 by 716 native canvas, exactly half the KOReader dimensions and exactly the same aspect. It removes the surrounding frame, matches the reference's mark width/center and caption baseline, and uniformly scales the canonical K instead of stretching it. Android's VectorDrawable, canonical logo and pre-Android startup page hashes remain identical. This is a host-only change with no Android rebuild or new decoded Android bitmap.

Export and --check pass, and the resulting PNG was visually inspected beside the actual KOReader asset. The content-versioned Icon path is `/mnt/us/android/kairos-icon-e3a21daab64f8a5e.png`; the installed Scriptlet and native catalog both resolve to it. The host archive SHA-256 is `e4ba5a9b5a0841a49dd1c8cbd26a0f1f1e295181ddd1b6948e6d161fa347a176`. Publication ran while Android was stopped and restored native power. The owner confirmed the overall size and white space now match well.

The owner subsequently requested a more distinct identity because the K/book idea still resembles KOReader, and asked for color concepts with viable monochrome rendering. Those concept previews do not replace the accepted cover automatically. Preserve these layout proportions when applying a selected identity. Private reference art/previews remain outside Git; no native framebuffer or book content was exported.
