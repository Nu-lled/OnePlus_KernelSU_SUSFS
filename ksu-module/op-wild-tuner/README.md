# OnePlus Wild Per-SoC UCLAMP & Efficiency Tuner (KernelSU / Magisk Module)

Optional, zero-daemon runtime companion module for `Nu-lled/OnePlus_KernelSU_SUSFS`.

## Key Properties
- **Reversible**: Disable or uninstall in KernelSU Manager and reboot to restore 100% pure kernel defaults.
- **Zero Background Overhead**: Runs once after `sys.boot_completed=1` (+15s OxygenOS PowerHAL settle delay), logs applied values to `/data/adb/op_wild_tuner.log`, and exits immediately.
- **All 6 Silicon Tiers Supported**: Auto-detects OnePlus 13 (`sun`/SM8750 Oryon dual-L2), SM8850/SM8845/SM8975, 4-cluster Snapdragons (SM8650/SM8550/SM8735), 3-cluster Snapdragons (SM8450/SM8475/SM7675/SM8635/SM7635/SM7550), 2-cluster SM6375, MediaTek all-big Dimensity 9300/9400/9500, and MediaTek big.LITTLE.
- **Configurable**: Edit `/data/adb/op_wild_tuner.conf` (`PROFILE=balanced|battery|performance`, feature toggles, optional `WAKELOCK_FALLBACK_MS`).
