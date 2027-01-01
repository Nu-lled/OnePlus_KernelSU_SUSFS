# Local Fork Hardening & Per-SoC Patches

All upstream `WildKernels/kernel_patches` patches remain intact (except `opt.force_schedutil` now defaults to `false` so SCX / Oplus HMBird / custom governors remain selectable). Local patches in this directory are applied cleanly afterward and preserve 100% GKI KMI/ABI compatibility.

## Structure

- `common/`:
  - `0001-cpufreq-fix-4cluster-min-limit-and-locking.patch`: Fixes 4-cluster overflow (`MIN_LIMIT_STORE_COUNT` 3→8), adds spinlock protection and immediate policy refresh.
  - `0002-wakelock-configurable-fallback-timeout.patch`: Replaces hardcoded 500ms userspace wakelock timeout with `/sys/module/wakelock/parameters/wakelock_fallback_timeout_ms` (default `0`).
  - `0003-jbd2-safe-mobile-commit-age.patch`: Sets `JBD2_DEFAULT_MAX_COMMIT_AGE` to `10` s.
  - `0004-f2fs-balanced-urgent-gc-sleep.patch`: Sets `DEF_GC_THREAD_URGENT_SLEEP_TIME` to `150` ms.
  - `0005-net-sock-balanced-sk-mem-packets.patch`: Sets `_SK_MEM_PACKETS` to `512`.
  - `0006-net-tcp-mobile-race-to-sleep-defaults.patch`: Mobile radio-friendly TCP defaults (`fin_timeout=20s`, `notsent_lowat=128KB`, `slow_start_after_idle=0`).
  - `0007-pm-wakeup-abi-safe-boeffla-wakelock-blocker.patch`: ABI-safe opt-in Boeffla-style wakelock blocker (`/sys/class/misc/boeffla_wakelock_blocker/wakelock_blocker`, empty by default, zero `struct wakeup_source` changes).
  - `0008-mm-mglru-default-min-ttl-1000ms.patch`: Sets MGLRU active working-set protection `min_ttl_ms` to `1000` ms on 6.1+.
  - `0009-fs-erofs-nowarn-opportunistic-alloc.patch`: Silences harmless `kverityd` / `__erofs_allocpage` `warn_alloc` stack-trace storms on 6.6.x/6.12.
- `common-tfo/`: KMI-matched TCP Fast Open client+server (`3`) default patches (5.10–6.18).
- `common-nobbr/`: Fixes `force_tcp_nodelay.patch` `optname` clobber bug on non-BBR builds.
- `rt-uclamp/384/` & `rt-uclamp/512/`: Per-SoC RT task `uclamp_min` default floor (`384` for Oryon/MTK all-big, `512` for DynamIQ/midrange) to stop brief RT tasks from spiking Prime cores to 100%.
- `soc/`:
  - `oryon_2cluster/`: Restores `CACHE_HOT_BUDDY` and `250 us` migration cost for dual-12 MB-L2 Oryon chips (SM8750/SM8850/SM8845/SM8975).
  - `mtk_allbig/`: Sets `150 us` migration cost for MediaTek all-big Dimensity 9300/9400/9500.
  - `qcom_4cluster/` & `qcom_3cluster/`: Sets `100 us` migration cost for shared-L3 ARM DynamIQ 3/4-cluster chips.
