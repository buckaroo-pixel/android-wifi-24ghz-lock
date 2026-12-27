#!/system/bin/sh
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 3; done
sleep 8

MODDIR="${0%/*}"
LOG="$MODDIR/debug.log"
BOUND_LIST="$MODDIR/bound_bssids.list"
LAST_TARGET=""

if [ -d "/data/misc/apexdata/com.android.wifi" ]; then
    STORE="/data/misc/apexdata/com.android.wifi/WifiConfigStore.xml"
else
    STORE="/data/misc/wifi/WifiConfigStore.xml"
fi

log_msg() {
    echo "$(date '+%Y-%m-%d %H:%M:%S'): $1" >> "$LOG"
    if [ "$(wc -l < "$LOG" 2>/dev/null || echo 0)" -gt 200 ]; then
        tail -n 100 "$LOG" > "${LOG}.tmp" && mv "${LOG}.tmp" "$LOG"
    fi
}

echo "--- Event-driven service v1.4.1 started $(date) ---" > "$LOG"

get_saved_psk() {
    local target_ssid="$1"
    [ ! -f "$STORE" ] && return
    awk -v s="&quot;$target_ssid&quot;" '
        /<Network>/ { in_net=1; matched=0; psk="" }
        in_net {
            if ($0 ~ "<string name=\"SSID\">" s "</string>") matched=1
            if ($0 ~ "<string name=\"PreSharedKey\">&quot;") {
                sub(/.*<string name="PreSharedKey">&quot;/, "")
                sub(/&quot;<\/string>.*/, "")
                psk=$0
            }
            if ($0 ~ "</Network>") {
                if (matched && psk != "") print psk
                in_net=0
            }
        }
    ' "$STORE" | head -n 1
}

find_24ghz_bssid() {
    local target_ssid="$1"
    cmd wifi list-scan-results 2>/dev/null | awk -v s="$target_ssid" '
        NR > 1 && $2 ~ /^24[0-9][0-9]$/ {
            line = $0
            sub(/^[^ \t]+[ \t]+[^ \t]+[ \t]+[^ \t]+[ \t]+[^ \t]+[ \t]+/, "", line)
            sub(/[ \t]+\[.*/, "", line)
            sub(/[ \t]+$/, "", line)
            if (line == s) {
                print tolower($1)
                exit
            }
        }
    '
}

check_and_bind() {
    STATUS=$(cmd wifi status 2>/dev/null)
    echo "$STATUS" | grep -q "Wifi is connected to" || return

    WIFI_INFO=$(echo "$STATUS" | grep -m 1 "WifiInfo:")
    FREQ=$(echo "$WIFI_INFO" | sed -n 's/.*Frequency: \([0-9]*\)MHz.*/\1/p')
    BSSID=$(echo "$WIFI_INFO" | sed -n 's/.*BSSID: \([0-9a-fA-F:]*\).*/\1/p' | tr 'A-F' 'a-f')
    SSID=$(echo "$WIFI_INFO" | sed -n 's/.*SSID: "\([^"]*\)".*/\1/p')
    NET_ID=$(echo "$WIFI_INFO" | sed -n 's/.*Net ID: \([0-9]*\).*/\1/p')
    SEC_TYPE=$(echo "$WIFI_INFO" | sed -n 's/.*Security type: \([0-9]*\).*/\1/p')

    [ -z "$FREQ" ] || [ "$FREQ" -le 3000 ] && return
    [ -z "$SSID" ] || [ "$SSID" = "<unknown ssid>" ] && return

    BSSID_24=$(find_24ghz_bssid "$SSID")

    if [ -n "$BSSID_24" ]; then
        [ "$BSSID_24" = "$LAST_TARGET" ] && return
        LAST_TARGET="$BSSID_24"
        log_msg "5GHz '$SSID' ($BSSID, ${FREQ}MHz, NetID=$NET_ID) -> rebinding to 2.4GHz $BSSID_24"

        if [ "$SEC_TYPE" = "0" ] || [ "$SEC_TYPE" = "6" ]; then
            [ -n "$NET_ID" ] && cmd wifi forget-network "$NET_ID" >/dev/null 2>&1
            cmd wifi set-ssid-roaming-mode "$SSID" none >/dev/null 2>&1
            if [ "$SEC_TYPE" = "6" ]; then
                cmd wifi connect-network "$SSID" owe -b "$BSSID_24" >/dev/null 2>&1
            else
                cmd wifi connect-network "$SSID" open -b "$BSSID_24" >/dev/null 2>&1
            fi
            grep -qx "$BSSID_24" "$BOUND_LIST" 2>/dev/null || echo "$BSSID_24" >> "$BOUND_LIST"
        else
            PSK=$(get_saved_psk "$SSID")
            if [ -n "$PSK" ]; then
                [ -n "$NET_ID" ] && cmd wifi forget-network "$NET_ID" >/dev/null 2>&1
                cmd wifi set-ssid-roaming-mode "$SSID" none >/dev/null 2>&1
                if [ "$SEC_TYPE" = "4" ]; then
                    cmd wifi connect-network "$SSID" wpa3 "$PSK" -b "$BSSID_24" >/dev/null 2>&1
                else
                    cmd wifi connect-network "$SSID" wpa2 "$PSK" -b "$BSSID_24" >/dev/null 2>&1
                fi
                grep -qx "$BSSID_24" "$BOUND_LIST" 2>/dev/null || echo "$BSSID_24" >> "$BOUND_LIST"
            else
                log_msg "Skipped '$SSID': could not read PSK from WifiConfigStore.xml"
            fi
        fi
    else
        if [ "$BSSID" != "$LAST_TARGET" ]; then LAST_TARGET="$BSSID"; log_msg "'$SSID' ($BSSID, ${FREQ}MHz) has no 2.4GHz AP with exact SSID match"; fi
    fi
}

check_and_bind

ip monitor link route | while read -r line; do
    if echo "$line" | grep -qE "wlan[0-9]+"; then
        sleep 2
        check_and_bind
    fi
done
