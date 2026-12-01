# Build environment for AOSP 7.1 (needs OpenJDK 8, Python 2 and pre-2.26 glibc).
FROM ubuntu:16.04

ARG UID=1000
ARG GID=1000

# Xenial left standard support; fall back to old-releases if the main mirror is gone.
RUN (apt-get update || (sed -i 's|http://[a-z.]*ubuntu.com|http://old-releases.ubuntu.com|g' /etc/apt/sources.list && apt-get update)) \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
	openjdk-8-jdk python git-core gnupg flex bison gperf build-essential zip unzip curl \
	zlib1g-dev gcc-multilib g++-multilib libc6-dev-i386 lib32ncurses5-dev lib32z-dev \
	x11proto-core-dev libx11-dev libgl1-mesa-dev libxml2-utils xsltproc bc rsync ccache \
	ca-certificates sudo locales \
 && rm -rf /var/lib/apt/lists/*

# Jack's client/server channel uses TLSv1, which OpenJDK 8u291+ disables ("SSL error
# when connecting to the Jack server").
RUN sed -i 's/^\(jdk.tls.disabledAlgorithms=\)SSLv3, TLSv1, TLSv1.1, /\1SSLv3, /' \
	/etc/java-8-openjdk/security/java.security \
 && grep -q '^jdk.tls.disabledAlgorithms=SSLv3, RC4' /etc/java-8-openjdk/security/java.security

RUN groupadd -g $GID builder && useradd -m -u $UID -g $GID -s /bin/bash builder \
 && echo 'builder ALL=(ALL) NOPASSWD:ALL' >/etc/sudoers.d/builder

# LC_ALL=C avoids the flex/bison locale crash; Jack needs a 4 GB heap.
ENV LC_ALL=C \
	USE_CCACHE=1 \
	CCACHE_DIR=/aosp/ccache \
	JACK_SERVER_VM_ARGUMENTS="-Dfile.encoding=UTF-8 -XX:+TieredCompilation -Xmx4g" \
	ANDROID_JACK_VM_ARGS="-Dfile.encoding=UTF-8 -XX:+TieredCompilation -Xmx4g"

USER builder
WORKDIR /aosp/src
