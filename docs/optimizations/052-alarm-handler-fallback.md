# OPT-052: Repair driverless Android alarm delivery

- Type: framework boot and timer reliability.
- Status: installed; repaired boot, real alarm API contracts, zero final delivery references and full recovery pass. Long suspend/wakeup remains untested.
- Date: 2026-10-29, America/Los_Angeles.

## Failure evidence

After the owner restarted Kindle and enabled SSH, the first request was correctly rejected because KOReader was still running (manager-test.bpJtTm). After normal KOReader exit, manager-test.thnSVF passed the unchanged memory guard but Android never reached sys.boot_completed. Its saved system log contains a system_server NullPointerException at AlarmManagerService$AlarmHandler.handleMessage: alarm.operation.send() dereferenced a null PendingIntent. The later SystemUI DeadSystemException is secondary. The runtime peaked at 216,211,456 bytes, failcnt and OOM kills were zero, and ordered recovery stopped Android and restored native power to 0. This is a framework crash, not a memory rejection or a manager-page result.

The fixed product lacks an alarm driver and uses AlarmManager's Handler fallback. Android N's old fallback assumes every due alarm has a PendingIntent, although direct IAlarmListener callbacks are valid. Its fallback also treats elapsed-realtime deadlines as Handler uptime and lets separately updated timer classes replace the handler's pending message. Prior host suspend creates a clock offset that can delay events; the fresh host boot exposed the null-operation failure quickly. The latter timing explanation is an inference from source and the reproduced stack, not a controlled suspend comparison.

## Change

The fallback now dispatches through the existing deliverAlarmsLocked/DeliveryTracker path, retaining direct listeners, PendingIntent completion, cancellation and wake-lock accounting. After extracting due events it reschedules future events. The no-driver scheduler selects one earliest batch/pending deadline, removes obsolete messages and posts a relative delay calculated from elapsed realtime. The native-driver branch is unchanged. No clock, kernel alarm device, host wake policy, VM/swap setting or memory limit is changed; this fallback does not wake a suspended Kindle.

The AOSP patch is frameworks/base/0005-alarm-handler-delivery.patch. services compiled in 38 seconds. A disposable --alarms instrumentation mode compiles against SDK 25 and exercises two one-shot direct listeners, a later wakeup PendingIntent, cancellation of both styles, earlier non-wakeup ordering and final zero broadcast reference count. It uses elapsed deadlines while the device stays awake, not a claim of hardware wake/suspend support. The real --preview and --history validations remain separate and pending. This fix is required to continue normal Android startup, not a smaller-memory replacement for the approved route.

## Installed candidate and first observation

The stopped-runtime installer verified all 38 runtime files and all 55 host files, with native power restored to 0. Comparing runtime manifests with the prior B2 release proves services.jar is the only changed runtime file. Its SHA-256 is 268f32d919e705200e2c0b6508aec046f7b158a6617390dcda03bcb9070374da. Runtime archive SHA-256 is 6595ec429fc94bc41ff09cfba4346f5475ffe6a3a325ff82d6af654caf05db76; host archive SHA-256 is 6d42396f6f6679b808576a42e7d7981ee25e683d85e53b9cf8f7c2a18d2550b8. The matching disposable runner SHA-256 is bea9307ebfa134cb412f2c76b51f37f661435c65f1e2ade083c1cd75267f2c32. Packages are in ignored android/private/alarm-fallback-20261029/package/.

The first repaired trial is manager-test.mWYGQG. Observed phases include container ready 1260.90, Java services ready 1292.34, boot completed 1296.75, controls ready 1305.25, app ready 1312.42 and reading 1313.23. This proves the repaired candidate crossed the prior failing boot stage. The host SSH connection then became unavailable before the alarm result and recovery could be read. The API contract, final memory/accounting and recovery are not yet accepted; first inspect that same saved trial when connectivity returns rather than restarting it based on an observation timeout.

## Accepted API result and recovery

After the owner woke Kindle, the same saved manager-test.mWYGQG result was read rather than rerun. DIRECT_PENDING_FUTURE_CANCEL_ALARMS_PASS verifies both one-shot direct listeners, the later PendingIntent, cancellation of both styles and earlier non-wakeup ordering. The first listener fired at 6,008 ms for its 6,000 ms deadline. Final Broadcast ref count is 0. The observed elapsed/uptime offset was 0 ms, so this run does not validate a long-suspend clock-offset scenario or host wakeup.

The driver result is 0, Android is stopped, owned locks are released and native preventScreenSaver is 0. Cgroup peak is 402,653,184 bytes at the unchanged 384 MiB cap, failcnt 78 and OOM kills 0. Request-to-reading is 53.70 s; stop request-to-stopped is 2.20 s. These are one repaired functional run, not a startup-speed comparison. Saved phases and measurements are summarized in data/052-alarm-fallback.tsv; raw logs/accounting remain ignored private artifacts. Actual manager page capture/history work continues as separate acceptance cases under this repaired runtime.
