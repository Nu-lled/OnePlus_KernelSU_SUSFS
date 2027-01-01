# OnePlus Wild Per-SoC Tuner (`op-wild-tuner` v1.1.0)

Optional, zero-daemon, SCX-aware KernelSU module for `Nu-lled/OnePlus_KernelSU_SUSFS`.

- Runs once after boot (`service.sh`) and exits — zero background daemon.
- **SCX-ready**: checks active `scaling_governor` and never overrides SCX / HMBird / WALT governors.
- Auto-detects all 6 OnePlus silicon tiers (`oryon_2cluster`, `qcom_4cluster`, `qcom_3cluster`, `qcom_2cluster`, `mtk_allbig`, `mtk_biglittle`).
- Adds userspace-only power controls: MGLRU `min_ttl_ms`, RT uclamp override, quiet `tracing_on`/`sched_schedstats`/`iostats`, always-on BLE/Wi-Fi scan reduction, optional ZRAM algorithm switch (`zstd`/`lz4`), opt-in kernel wakelock blocker list, and opt-in Oplus charging bypass.
- Edit `/data/adb/op_wild_tuner.conf` to switch `PROFILE` (`balanced` | `battery` | `performance`) or toggle any knob.
- Inspect `/data/adb/op_wild_tuner.log` to confirm applied values. Disable in KernelSU Manager and reboot to revert completely.
