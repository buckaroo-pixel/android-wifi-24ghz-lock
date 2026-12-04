#!/system/bin/sh
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 3; done
sleep 10

STORE="/data/misc/apexdata/com.android.wifi/WifiConfigStore.xml"
LOG="${0%/*}/debug.log"
LAST_BSSID=""

echo "--- Event-driven service started $(date) ---" > "$LOG"

check_and_bind() {
    STATUS=$(cmd wifi status 2>/dev/null)
    echo "$STATUS" | grep -q "Wifi is connected to" || return

    WIFI_INFO=$(echo "$STATUS" | grep -m 1 "WifiInfo:")
    FREQ=$(echo "$WIFI_INFO" | sed -n 's/.*Frequency: \([0-9]*\)MHz.*/\1/p')
    BSSID=$(echo "$WIFI_INFO" | sed -n 's/.*BSSID: \([0-9a-fA-F:]*\).*/\1/p')
    SSID=$(echo "$WIFI_INFO" | sed -n 's/.*SSID: "\([^"]*\)".*/\1/p')

    [ -z "$FREQ" ] || [ "$FREQ" -le 3000 ] && return
    [ "$BSSID" = "$LAST_BSSID" ] || [ -z "$SSID" ] && return

    LAST_BSSID="$BSSID"
    BSSID_24=$(cmd wifi list-scan-results 2>/dev/null | awk -v s="$SSID" '$2 ~ /^24[0-9][0-9]$/ && index($0, s) {print $1; exit}')

    if [ -n "$BSSID_24" ] && [ -f "$STORE" ]; then
        echo "$(date): New 5GHz router '$SSID' ($BSSID) -> binding to 2.4GHz $BSSID_24" >> "$LOG"
        cp "$STORE" "${STORE}.bak"
        awk -v s="&quot;$SSID&quot;" -v b="$BSSID_24" '
            /<Network>/ { in_net=1; matched=0; has_bssid=0; buf="" }
            in_net {
                if ($0 ~ "<string name=\"SSID\">" s "</string>") matched=1
                if ($0 ~ "<string name=\"BSSID\">") {
                    $0 = "<string name=\"BSSID\">" b "</string>"
                    has_bssid=1
                }
                if ($0 ~ "</Network>") {
                    if (matched && !has_bssid) {
                        sub(/<string name="SSID">/, "<string name=\"BSSID\">" b "</string>\n<string name=\"SSID\">", buf)
                    }
                    print buf $0
                    in_net=0
                    next
                }
                buf = buf $0 "\n"
                next
            }
            { print }
        ' "${STORE}.bak" > "$STORE"
        chmod 600 "$STORE"
        chown system:system "$STORE"
        svc wifi disable
        sleep 2
        svc wifi enable
    else
        echo "$(date): '$SSID' is 5GHz-only, skipping" >> "$LOG"
    fi
}

check_and_bind

ip monitor address dev wlan0 | while read -r line; do
    echo "$line" | grep -q "inet " && sleep 2 && check_and_bind
done
