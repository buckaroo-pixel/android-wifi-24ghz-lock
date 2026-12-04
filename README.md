# Wi-Fi 2.4GHz Auto-Connect

A lightweight, event-driven **SukiSU Ultra / KernelSU / Magisk** module for Android that automatically locks dual-band Wi-Fi networks to their **2.4 GHz BSSID** upon connection.

## Why Use This Module?

On many Android devices (especially Qualcomm-based phones running Realme UI, ColorOS, OxygenOS, or HyperOS on Android 11–15+), enabling **Personal Hotspot (Wi-Fi Sharing)** while connected to a **dual-band Wi-Fi network** (single SSID broadcasting both 2.4 GHz and 5 GHz) causes the hotspot to automatically shut off within **30–60 seconds**.

### Root Causes of the Hotspot Drop:
1. **5 GHz DFS Channel & Antenna Concurrency Limits:** Android defaults to 5 GHz on dual-band routers. Many 5 GHz routers operate on DFS channels (channels 52–144), where smartphone Wi-Fi drivers (e.g., Qualcomm `qcacld-3.0`) are restricted from broadcasting a SoftAP. Maintaining a 5 GHz client connection while simultaneously hosting a hotspot causes radio scheduling conflicts and SoftAP timeouts.
2. **Aggressive Band Steering:** Even if the hotspot starts while temporarily on 2.4 GHz, Android's background roaming logic quickly switches the primary connection (`wlan0`) back to 5 GHz, breaking the active Wi-Fi bridge and forcing the system to shut down the hotspot.
3. **No Native Band Lock in Android UI:** Stock Android and OEM skins do not allow users to lock a saved network to 2.4 GHz only.

### How This Module Solves It:
By locking dual-band networks to their **2.4 GHz BSSID** in `WifiConfigStore.xml`, the Wi-Fi radio operates in stable **Single Channel Concurrency (SCC)** mode (2.4 GHz client + 2.4 GHz hotspot), preventing background band-hopping and keeping Personal Hotspot active indefinitely.

## Features

- **Zero Background Polling (0% CPU Idle):** Uses `ip monitor address` across `wlan*` interfaces to react to kernel IPv4/IPv6 network events instead of running continuous background loops.
- **Unicode / Non-ASCII SSID Support:** Matches the 2.4 GHz BSSID by SSID first and falls back to the router's 5-octet MAC prefix (OUI), handling Cyrillic, emoji, and escaped SSIDs reliably.
- **Safe Config Injection:** Temporarily disables Wi-Fi before modifying `WifiConfigStore.xml` so `WifiService` in-memory cache does not overwrite the new BSSID binding.
- **Targeted Clean Uninstall:** Tracks module-injected BSSIDs in `bound_bssids.list` and removes only those specific bindings and `.bak` files upon module removal.

## Known Limitations

- **Multi-Node Mesh Networks:** Because the module binds a network to a single 2.4 GHz access point BSSID, seamless roaming between multiple nodes in a Mesh Wi-Fi system will be disabled for that SSID until the network is forgotten or the module is uninstalled.
- **First-Connection Toggle:** The very first time you connect to a new dual-band router on 5 GHz, Wi-Fi will briefly toggle off and on once (about 2 seconds) to apply the 2.4 GHz BSSID lock.

## Requirements

- Rooted Android device with **SukiSU Ultra**, **KernelSU**, or **Magisk**
- Android 10+ (supports both `/data/misc/apexdata/com.android.wifi/` and legacy `/data/misc/wifi/`)


> **Tip:** For maximum stability, set your phone's Personal Hotspot band to **2.4 GHz** and disable **"Automatically turn off hotspot when no devices are connected"** in Android Hotspot settings.

## Verification & Logs

Check the module log via Termux or ADB:

```bash
su -c "cat /data/adb/modules/wifi_24ghz_prefer/debug.log"