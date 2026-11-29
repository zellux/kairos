#!/bin/sh
# Build only an explicit disposable APK; never stage it in a product image.
set -eu
HOST=${1:-${KAIROS_BUILD_HOST:?Set KAIROS_BUILD_HOST or pass a build host}}
HERE=$(CDPATH= cd "$(dirname "$0")" && pwd)
ssh "$HOST" mkdir -p aosp/kairos-checks/fixture
scp "$HERE/kairos-fixture/FixtureActivity.java" "$HOST:aosp/kairos-checks/fixture/"
ssh "$HOST" 'docker run --rm -i -u builder -e USER=builder \
    -v "$HOME/aosp:/aosp" aosp-7.1-builder bash -s' <<'SH'
set -eu
stage=$(mktemp -d /aosp/pkg/kairos-fixture.XXXXXX)
trap 'rm -rf "$stage"' EXIT
src=/aosp/src
tools=/aosp/out/src/host/linux-x86
python - "$stage/AndroidManifest.xml" <<'PY'
import sys
import xml.etree.ElementTree as E
ns = 'http://schemas.android.com/apk/res/android'
E.register_namespace('android', ns)
def attrs(**items):
    return {'{' + ns + '}' + key: value for key, value in items.items()}
root = E.Element('manifest', dict({'package': 'org.kairos.fixture'},
                                **attrs(versionCode='1', versionName='test-1')))
E.SubElement(root, 'uses-sdk', attrs(minSdkVersion='25', targetSdkVersion='25'))
app = E.SubElement(root, 'application', attrs(label='Kairos test fixture', allowBackup='false',
                   hardwareAccelerated='false', theme='@android:style/Theme.Material.Light.NoActionBar'))
E.SubElement(app, 'meta-data', attrs(name='org.kairos.fixture.owner', value='kairos-ui-tests'))
E.SubElement(app, 'activity', attrs(name='.FixtureActivity', exported='true', screenOrientation='portrait'))
for index in range(1, 15):
    label = 'Fixture %02d' % index
    if index == 14:
        label += ' - A deliberately long application label for wrapping and bounded catalog metadata ' * 3
    alias = E.SubElement(app, 'activity-alias', attrs(name='.Fixture%02d' % index,
                         targetActivity='.FixtureActivity', exported='true', label=label))
    intent = E.SubElement(alias, 'intent-filter')
    E.SubElement(intent, 'action', attrs(name='android.intent.action.MAIN'))
    E.SubElement(intent, 'category', attrs(name='android.intent.category.LAUNCHER'))
E.ElementTree(root).write(sys.argv[1], encoding='utf-8', xml_declaration=True)
PY
mkdir "$stage/classes"
javac -source 1.7 -target 1.7 -bootclasspath "$src/prebuilts/sdk/25/android.jar" \
    -d "$stage/classes" /aosp/kairos-checks/fixture/FixtureActivity.java
"$tools/bin/dx" --dex --output="$stage/classes.dex" "$stage/classes"
"$tools/bin/aapt" package -f -M "$stage/AndroidManifest.xml" \
    -I "$src/prebuilts/sdk/25/android.jar" -F "$stage/unsigned.apk"
cd "$stage"
"$tools/bin/aapt" add unsigned.apk classes.dex >/dev/null
"$tools/bin/zipalign" -f 4 unsigned.apk aligned.apk
java -Djava.library.path="$tools/lib64" -jar "$tools/framework/signapk.jar" \
    "$src/build/target/product/security/testkey.x509.pem" \
    "$src/build/target/product/security/testkey.pk8" aligned.apk /aosp/pkg/kairos-fixture.apk
"$tools/bin/dexdump" /aosp/pkg/kairos-fixture.apk | grep -F "Lorg/kairos/fixture/FixtureActivity;" >/dev/null
count=$("$tools/bin/aapt" dump xmltree /aosp/pkg/kairos-fixture.apk AndroidManifest.xml | grep -c 'E: activity-alias')
test "$count" = 14
sha256sum /aosp/pkg/kairos-fixture.apk
echo "KAIROS_FIXTURE_BUILT aliases=$count permissions=none"
SH
