# OPT-037: Native Library launch boundary

Status: adopted; combined inherited-handle/strict-mask boot and actual Library launch/return accepted.

## Failure preserved

The first real Library entry was visible and invoked the reader, but trial cyOfyM returned home before Android display ownership. Its guest log reported Zygote Not whitelisted : /dev/kmsg and Unable to construct file descriptor table. The native launcher had supplied an extra logging descriptor that an SSH launch did not carry. The existing environment cleanup did not close file descriptors.

The trial used 384 MiB with 468996 KiB host MemAvailable. Guest peak was 94334976 bytes, memory-limit hits zero and OOM kills zero. Request/container-ready/restoring/stopped monotonic times were 335539.83 / 335542.99 / 335562.68 / 335564.39. Cleanup completed; the owner observed a flash and return home. This is a failed entry launch, not a memory-pressure failure or a completed reading session.

## Repair and validation

The static container boundary closes inherited descriptors above stderr before pivot_root and Android init. It enumerates procfs, excludes its own directory handle, retains explicitly redirected stdio and fails closed on enumeration/close errors. It does not weaken Zygote's descriptor whitelist or change the signed APK, AOT, framework boot image or app data.

The unprivileged C regression uses the actual cleanup function and real inherited regular files, character devices, directories, pipes, sockets and descriptor 97. It requires each to be closed while stdin/stderr and a redirected stdout pipe remain usable. The regression passed; the ARM static helper build exited zero. The helper SHA-256 is fea3f11667aa59d72609ce9380f690e3499fa3d96a0a7cda3329ec36fd6e21f0. The stopped-device replacement was atomic, with the previous helper preserved as container-enter.before-fd-cleanup.

A separate background trial deliberately opens a harmless caller descriptor before the public headless boot test. This exercises the same inheritance boundary without touching the native screen or physical input. Its complete boot/cleanup result is recorded after completion.

## Strict-mask follow-up

The deliberately inherited-descriptor trial hdQNLb removed the Zygote whitelist failure: its log showed system_server created and the Zygote command socket accepting connections. Complete startup nevertheless failed because the test caller also used umask 077. Private /dev/graphics was created without traversal permission for the system-UID SurfaceFlinger, which aborted with framebuffer Permission denied. Guest peak was 109797376 bytes, no limit hits and no OOM kills. The failed attempt and cleanup are retained; this is not a successful full boot.

The namespace assembly shell now explicitly uses umask 022 before creating its private device directories. The change affects only that process and its children, not a host-global policy. Host private-state permissions remain independently protected. The combined follow-up repeats the inherited descriptor and caller umask 077. It must pass full headless boot, zero physical frames/input exposure and complete cleanup before another Library retry.

The home Scriptlet also uses the existing idempotent start action. Native launch redelivery cannot act as a toggle/cancel request. Mutating requests to an existing reader lease receive a monotonic request.<action> trace, without user content. The loading Cancel and pull-down menu remain the user-visible return controls.

## Combined background result

Trial jH4VLG passed with an intentionally inherited regular-file descriptor and caller umask 077. The live private directory modes were /dev/graphics=755 root:root, /dev/input=755 root:root and fb0=660 system:graphics. Android services, controls and WeRead content reached readiness; duplicate start was traced and kept the same session. The public smoke test verified physical frames zero, no physical touch node, automatic stop, all layer locks released and original power restored.

At 384 MiB, request to content was 56.39 s and restoration 1.72 s. Guest peak was 402653184 bytes, limit hits 5272 and OOM kills zero. The earlier failed descriptor/mask attempts remain recorded. The corrected idempotent entry was republished after this successful background result; actual user launch/return is still a separate pending step.

An additional intervening pre-repair session QzOLmw is retained separately: 384 MiB, host available 466080 KiB, request/container-ready/restoring/stopped at 335737.78 / 335740.82 / 335882.76 / 335883.39, with startup-failed before service readiness. Access to its saved guest diagnostic log timed out after device sleep, so its exact exception is not yet confirmed and is not silently attributed to the earlier descriptor error.

## Actual Library acceptance

Trial 0dyLgK passed on 2026-10-28. The owner reported that Library launch now works, entering takes a while, and the subsequent experience is acceptable. This was a real owner-operated Library launch, not an SSH start. The default power profile was keep_virtual_awake=1. Exit was user-request; Android stopped, every foreground/framework/reader lock and the owned cgroup were released, native Xorg/window manager were running and preventScreenSaver was zero.

[Raw milestones and resources](data/037/library-acceptance.tsv): 384 MiB with 479644 KiB host MemAvailable; controls ready at 30.07 s, first observed driver frame at 36.49 s, app content at 63.08 s and cleanup in 5.73 s. Guest peak was 402653184 bytes, limit hits 4547, OOM kills zero. The app's own AMS content-window total was 25.697 s. These intervals begin at the host request, not the exact Library tap; driver submission is not panel completion. Startup remains the main visible delay. No comparative speedup is inferred from this one launch.

The basic Library launch, reading, short sleep/wake and pull-down return workflow is accepted. Long reading, kernel suspend/hibernation, long-sleep networking and battery behavior remain outside this acceptance. Earlier failures and the unconfirmed QzOLmw diagnostic cause are retained above.
