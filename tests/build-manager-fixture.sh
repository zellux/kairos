#!/bin/sh
# Build disposable, test-key-signed UI fixtures; never include them in a release.
set -eu
HOST=${1:-${KAIROS_BUILD_HOST:?Set KAIROS_BUILD_HOST or pass a build host}}
HERE=$(CDPATH= cd "$(dirname "$0")" && pwd)
ssh "$HOST" mkdir -p aosp/kairos-checks/manager
scp "$HERE/manager-fixture/ManagerFixtureActivity.java" "$HERE/manager-instrumentation/ManagerTest.java" "$HOST:aosp/kairos-checks/manager/"
ssh "$HOST" 'docker run --rm -i -u builder -e USER=builder \
    -v "$HOME/aosp:/aosp" aosp-7.1-builder bash -s' <<'SH'
set -eu
stage=$(mktemp -d /aosp/pkg/kairos-manager.XXXXXX)
trap 'rm -rf "$stage"' EXIT
src=/aosp/src
tools=/aosp/out/src/host/linux-x86
sdk=$src/prebuilts/sdk/25/android.jar
mkdir "$stage/classes" "$stage/test-classes"
javac -source 1.7 -target 1.7 -bootclasspath "$sdk" -d "$stage/classes" /aosp/kairos-checks/manager/ManagerFixtureActivity.java
javac -source 1.7 -target 1.7 -bootclasspath "$sdk" -d "$stage/test-classes" /aosp/kairos-checks/manager/ManagerTest.java
"$tools/bin/dx" --dex --output="$stage/fixture.dex" "$stage/classes"
"$tools/bin/dx" --dex --output="$stage/test.dex" "$stage/test-classes"
for kind in 1 2 test; do
    if [ "$kind" = test ]; then
        cat >"$stage/AndroidManifest.xml" <<'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="org.kairos.managertest" android:versionCode="1">
<uses-sdk android:minSdkVersion="25" android:targetSdkVersion="25" />
<application android:label="Kairos disposable UI tests" android:allowBackup="false" />
<instrumentation android:name=".ManagerTest" android:targetPackage="org.kairos.launcher" />
</manifest>
XML
        cp "$stage/test.dex" "$stage/classes.dex"
        output=kairos-manager-instrumentation.apk
    else
        cat >"$stage/AndroidManifest.xml" <<XML
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="org.kairos.managerfixture" android:versionCode="$kind" android:versionName="test-$kind">
<uses-sdk android:minSdkVersion="25" android:targetSdkVersion="25" />
<application android:label="Kairos manager fixture" android:allowBackup="false" android:hardwareAccelerated="false" android:theme="@android:style/Theme.Material.Light.NoActionBar">
<meta-data android:name="org.kairos.test.owner" android:value="kairos-manager-tests" />
<activity android:name=".ManagerFixtureActivity" android:exported="true"><intent-filter><action android:name="android.intent.action.MAIN" /><category android:name="android.intent.category.LAUNCHER" /></intent-filter></activity>
</application></manifest>
XML
        cp "$stage/fixture.dex" "$stage/classes.dex"
        output=kairos-manager-fixture-$kind.apk
    fi
    "$tools/bin/aapt" package -f -M "$stage/AndroidManifest.xml" -I "$sdk" -F "$stage/unsigned.apk"
    (cd "$stage"; "$tools/bin/aapt" add unsigned.apk classes.dex >/dev/null)
    "$tools/bin/zipalign" -f 4 "$stage/unsigned.apk" "$stage/aligned.apk"
    java -Djava.library.path="$tools/lib64" -jar "$tools/framework/signapk.jar" "$src/build/target/product/security/testkey.x509.pem" "$src/build/target/product/security/testkey.pk8" "$stage/aligned.apk" "/aosp/pkg/$output"
    sha256sum "/aosp/pkg/$output"
done
echo MANAGER_FIXTURES_BUILT
SH
