#!/bin/sh
# Name: WeRead
# Author: WeRead on Kindle
# Icon: /mnt/us/android/wereader-icon.png
# WEREADER_HOME_ENTRY_V1
# The Scriptlet owns only this short request. Its launcher must finish its
# native redraw before the detached reader takes over the screen.
if [ -x /mnt/base-us/android/android-reader.sh ]; then
    /mnt/base-us/android/android-reader.sh start
else
    echo 'WeRead is not installed. Reinstall the reader runtime.'
    sleep 5
fi
