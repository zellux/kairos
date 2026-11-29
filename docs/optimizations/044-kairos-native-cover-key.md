# OPT-044: Version the native Kairos cover path

- Type: native Library asset delivery fix.
- Status: adopted; installed file/catalog checks and owner-visible native Library cover confirmation passed.
- Date: 2026-10-29, America/Los_Angeles.

## Problem and change

The owner still saw the old Kairos cover in Kindle Library after OPT-042. The installed PNG already matched the new image SHA-256, and the owned Scriptlet and catalog both referenced the unchanged /mnt/us/android/kairos-icon.png path. File/checksum verification had established asset delivery, not visible thumbnail invalidation. The unchanged path is the suspected native image-cache key; it is not an Android launcher rendering failure.

The canonical asset exporter now writes a content-versioned Icon header into the owned Kairos Scriptlet. The host packager supplies that PNG under a name containing the first 16 hexadecimal digits of its SHA-256 and rejects a stale header before publishing an archive. It also retains the stable PNG for older installed entries. No database edits, unrelated cover deletion, UI restart or device reboot is needed. Future exported image changes obtain a new native cover address automatically.

## Checks and results

- Canonical asset export and --check pass; SVG, PNG and Android drawable bytes are unchanged by this fix.
- The real host archive has 50 verified manifest entries, including the versioned image; its Icon reference resolves to exactly those bytes.
- A disposable packaging fixture with the old stable header is rejected before archive publication.
- New path: /mnt/us/android/kairos-icon-ea9df7e10e68d4e2.png.
- PNG SHA-256 remains ea9df7e10e68d4e2e8e37f8b33b55ebafd0f7bcc9c3302343fbbc55011a388df.

The host-only update preserves the Android runtime, installed apps and data. Native catalog metadata and owner-visible Library appearance must be checked separately; no physical screen/touch session is started for this fix. Device observations follow below.

## Reproduction and rollback

Export the canonical logo, package the reader host files, verify the manifest, install while stopped and republish the owned Kairos Scriptlet using android-install-reader.sh install kairos. Inspect only Kairos's catalog row and confirm p_thumbnail names the new file. Retain the old host kit as rollback. Raw device/package evidence stays in ignored android/private/kairos-icon-cache-fix-20261029/.

## Native indexing follow-up

The first versioned host update installed correctly but /var/local/cc.db still held the old thumbnail address. A supported single-file reScanFile request and triggerUpdate request alone did not change that observed row. Writing the already-owned Scriptlet in place then produced the new native thumbnail reference; both the legacy Entries table and the asset file visible in KPPMainApp's mount namespace were checked. The updated catalog contained one Kairos location, pointing at /mnt/us/android/kairos-icon-ea9df7e10e68d4e2.png. No catalog SQL writes were performed.

The installer now keeps atomic rename for first publication and stages the complete small Scriptlet before writing an existing owned entry in place. This gives the native watcher a modification/close-write event rather than relying on rename-over-existing. The upstream [Scriptlet extractor](https://github.com/KindleModding/sh_integration/blob/master/extractor/main.c) has distinct ADD and UPDATE paths; UPDATE removes old metadata before re-extracting it. The observed distinction motivates this fix, without claiming every firmware's watcher behaves identically. An extra rename/touch probe was inconclusive because its timestamp precondition failed; it is not counted as a successful refresh test.

Native scripts and 50 host manifest entries verify; Android remains stopped and preventScreenSaver is restored to 0. The owner was asked to revisit Library and confirm the visible folded-page K. That final appearance check is separate from verified file/catalog delivery.

The final host package is 60,788 bytes with SHA-256 d069d21c9ff4d961026ecf11d9d365c3e98f3b326634778437a7f761acf5ce2a, built from host source through 416aece. Its 50 manifest entries and the installed owned Scriptlet verify. A clean package-only set, paired with the unchanged runtime, is under ignored android/private/kairos-cover-release-20261029/.

## Owner acceptance, 2026-10-29

After revisiting Library, the owner confirmed that Kairos now displays the new folded-page K logo. This closes the native cover-delivery issue. The confirmation covers the Library image only; deferred physical launcher navigation, gestures and sleep/wake acceptance are unchanged.
