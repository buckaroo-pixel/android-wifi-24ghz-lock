#!/system/bin/sh
MODDIR="${0%/*}"
BOUND_LIST="$MODDIR/bound_bssids.list"

if [ -d "/data/misc/apexdata/com.android.wifi" ]; then
    STORE="/data/misc/apexdata/com.android.wifi/WifiConfigStore.xml"
else
    STORE="/data/misc/wifi/WifiConfigStore.xml"
fi

if [ -f "$STORE" ] && [ -f "$BOUND_LIST" ]; then
    while IFS= read -r bssid; do
        [ -n "$bssid" ] && sed -i "/<string name=\"BSSID\">$bssid<\/string>/d" "$STORE"
    done < "$BOUND_LIST"
    chmod 600 "$STORE"
    chown system:system "$STORE"
fi

rm -f "${STORE}.bak"
