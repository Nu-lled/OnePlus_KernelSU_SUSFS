# OnePlus Wild Per-SoC Tuner Configuration
# Persistent copy lives at /data/adb/op_wild_tuner.conf (survives module updates).

# Profile: balanced | battery | performance
PROFILE="balanced"

# Seconds to wait after sys.boot_completed=1 before applying settings
BOOT_SETTLE_SEC=15

# Feature toggles (1 = enabled, 0 = disabled)
ENABLE_UCLAMP=1
ENABLE_RT_UCLAMP=1
ENABLE_SCHEDUTIL=1
ENABLE_NET_PACING=1
ENABLE_VM_TUNING=1
ENABLE_MGLRU=1
ENABLE_QUIET_OVERHEAD=1

# Disable Android always-on background BLE & Wi-Fi location scanning when BT/Wi-Fi are off
# (1 = reduce background radio/modem wakeups, 0 = leave Android defaults untouched)
REDUCE_RADIO_SCANS=1

# Optional ZRAM compression algorithm override: keep | zstd | lz4
# "keep" preserves OxygenOS/ROM default; "zstd" gives tighter RAM compression
ZRAM_COMP_ALGO="keep"

# Optional kernel userspace wakelock fallback timeout in ms (0 = safe kernel default)
WAKELOCK_FALLBACK_MS=0

# Optional ABI-safe Boeffla kernel wakelock blocker list (semicolon-separated, empty = off)
# Example: WAKELOCK_BLOCKLIST="qcom_rx_wakelock;wlan_rx_wake"
WAKELOCK_BLOCKLIST=""

# Optional Oplus charging bypass (0 = stock SuperVOOC charging, 1 = pause/bypass charging via Oplus node)
OPLUS_BYPASS_CHARGING=0
