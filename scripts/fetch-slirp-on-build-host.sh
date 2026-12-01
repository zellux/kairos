#!/bin/sh
# Pinned official static ARMv7 release; no build-host package installation.
set -eu
HOST=${1:-${KAIROS_BUILD_HOST:?Set KAIROS_BUILD_HOST or pass a build host}}
ssh "$HOST" sh -s <<'EOF'
set -eu
D=$HOME/aosp/pkg/slirp4netns-v1.3.6
mkdir -p "$D"
cd "$D"
BASE=https://github.com/rootless-containers/slirp4netns/releases/download/v1.3.6
curl -fL --retry 2 --max-time 60 "$BASE/slirp4netns-armv7l" -o slirp4netns-armv7l.tmp
echo '2ad03ac074257a451d530e98755518e07ece67ed0a3f8bca23879c0bc2211e4c  slirp4netns-armv7l.tmp' | sha256sum -c -
curl -fL --retry 2 --max-time 30 "$BASE/SHA256SUMS" -o SHA256SUMS
echo 'c6388065fbfffd77394a519ebaf318ca7d26ba2a382cb1617b8c4c1cdc2c2ca6  SHA256SUMS' | sha256sum -c -
mv slirp4netns-armv7l.tmp slirp4netns-armv7l
sha256sum --ignore-missing -c SHA256SUMS
chmod 0755 slirp4netns-armv7l
file slirp4netns-armv7l
EOF
