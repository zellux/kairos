#!/bin/sh
# Host-wide memory settings held for one framework session. Source after
# android-memory-budget.sh. Every change is journaled in the session
# directory before it is made; android-framework-recover.sh undoes it, so
# owner death and retried recovery restore the original host state.

host_overcommit_read() { IFS= read -r host_vm_value </proc/sys/vm/overcommit_memory; }
host_overcommit_write() { printf '%s\n' "$1" >/proc/sys/vm/overcommit_memory; }

# Linux 4.9 heuristic overcommit (mode 0) counts only free memory, file cache
# minus shmem and free swap as available. ART's memfd-backed heaps are shmem,
# so once zram fills, 64 MiB private mappings (heaps, JIT cache, zygote fork)
# are refused even though the cgroup limit still has room.
host_overcommit_mode() {
    case "${ANDROID_HOST_OVERCOMMIT:-auto}" in
        auto) if android_memory_is_lowram; then echo always; else echo keep; fi ;;
        always|keep) echo "${ANDROID_HOST_OVERCOMMIT}" ;;
        *) echo 'ANDROID_HOST_OVERCOMMIT must be auto, always or keep' >&2; return 1 ;;
    esac
}

host_overcommit_apply() {
    host_mode=$(host_overcommit_mode) || return 1
    [ "$host_mode" = always ] || return 0
    host_overcommit_read || return 1
    case "$host_vm_value" in 0|2) ;; 1) return 0 ;; *) return 1 ;; esac
    printf '%s\n' "$host_vm_value" >"$1/overcommit.tmp" || return 1
    mv "$1/overcommit.tmp" "$1/overcommit.original" || return 1
    host_overcommit_write 1
}

host_overcommit_restore() {
    [ -f "$1/overcommit.original" ] || return 0
    [ ! -e "$1/overcommit.restored" ] || return 0
    IFS= read -r host_vm_original <"$1/overcommit.original" || return 1
    case "$host_vm_original" in 0|2) ;; *) return 1 ;; esac
    host_overcommit_write "$host_vm_original" || return 1
    touch "$1/overcommit.restored"
}
