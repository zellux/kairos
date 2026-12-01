#!/bin/sh
# Push our device tree and AOSP patches into the source tree on the build host,
# applying each patch once (already-applied patches are skipped).
#
#   scripts/sync-to-build-host.sh [host]
set -e
HOST=${1:-${KAIROS_BUILD_HOST:?Set KAIROS_BUILD_HOST or pass a build host}}
SRC=aosp/src
cd "$(dirname "$0")/.."

# Do not delete remote files: the build tree may contain separate experiments.
rsync -a device/wereader/ "$HOST:$SRC/device/wereader/"
rsync -a patches/ "$HOST:aosp/patches/"

ssh "$HOST" bash -s <<'EOF'
set -e
cd ~/aosp/patches
for p in $(find . -name '*.patch' | sort); do
	project=$(dirname "${p#./}")
	cd ~/aosp/src/"$project"
	# Later patches can change adjacent context. The reverse dry-run still
	# checks every actual changed line, with less surrounding context required.
	if git apply --reverse --check -C0 ~/aosp/patches/"$p" 2>/dev/null; then
		echo "already applied: $p"
	else
		git apply ~/aosp/patches/"$p"
		echo "applied: $p"
	fi
	cd ~/aosp/patches
done
EOF
