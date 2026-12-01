#!/bin/sh
# Name: Kairos
# Author: Kairos
# Icon: /mnt/us/android/kairos-icon-40591dcf4dfd8c2e.png
# KAIROS_HOME_ENTRY_V1
# Keep native startup visible until the Android controls can take over.
if [ -x /mnt/base-us/android/android-kairos-native-start.sh ]; then
    exec /mnt/base-us/android/android-kairos-native-start.sh
elif [ -x /var/local/kairos/android-kairos-native-start.sh ]; then
    exec /var/local/kairos/android-kairos-native-start.sh
elif [ -x /mnt/base-us/android/android-reader.sh ]; then
    /mnt/base-us/android/android-reader.sh start kairos
elif [ -x /var/local/kairos/android-reader.sh ]; then
    /var/local/kairos/android-reader.sh start kairos
else
    echo 'Kairos is not installed. Reinstall the launcher runtime.'
    sleep 5
fi
