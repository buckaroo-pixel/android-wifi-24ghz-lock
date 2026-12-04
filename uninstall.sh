#!/system/bin/sh
STORE="/data/misc/apexdata/com.android.wifi/WifiConfigStore.xml"
if [ -f "$STORE" ]; then
    sed -i '/<string name="BSSID">.*<\/string>/d' "$STORE"
    chmod 600 "$STORE"
    chown system:system "$STORE"
fi
rm -f "${STORE}.bak"
