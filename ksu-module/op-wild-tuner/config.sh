# OnePlus Wild Per-SoC Tuner configuration
# Persistent copy lives at /data/adb/op_wild_tuner.conf (preserved across module updates).

# Profile: balanced (default) | battery | performance
PROFILE="balanced"

# Feature toggles (1 = enabled, 0 = disabled)
ENABLE_UCLAMP=1
ENABLE_SCHEDUTIL=1
ENABLE_NET_PACING=1
ENABLE_VM_TUNING=1

# Optional fallback timeout (ms) for indefinite userspace wakelocks
# Requires fork local patch 0002-wakelock-configurable-fallback-timeout.patch
# 0 = standard Android behavior (recommended for audio/VoIP/alarm stability)
# Example optional ceiling: 15000 (15 seconds)
WAKELOCK_FALLBACK_MS=0

# Post-boot settle delay (seconds) so OxygenOS init & PowerHAL finish first
BOOT_SETTLE_SEC=15
