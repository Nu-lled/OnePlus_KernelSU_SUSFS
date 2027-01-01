#!/system/bin/sh
MODDIR="${0%/*}"
CONF_PERSIST="/data/adb/op_wild_tuner.conf"
LOG_FILE="/data/adb/op_wild_tuner.log"

[ -f "$MODDIR/config.sh" ] && . "$MODDIR/config.sh"
if [ ! -f "$CONF_PERSIST" ] && [ -f "$MODDIR/config.sh" ]; then
  cp "$MODDIR/config.sh" "$CONF_PERSIST" 2>/dev/null || true
fi
[ -f "$CONF_PERSIST" ] && . "$CONF_PERSIST"

. "$MODDIR/profiles.sh"

_wait=0
while [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ] && [ "$_wait" -lt 180 ]; do
  sleep 2
  _wait=$((_wait + 2))
done
sleep "${BOOT_SETTLE_SEC:-15}"

: > "$LOG_FILE"
_plat="$(getprop ro.board.platform 2>/dev/null || true)"
_soc="$(getprop ro.soc.model 2>/dev/null || getprop ro.hardware 2>/dev/null || true)"
_model="$(getprop ro.product.model 2>/dev/null || true)"
_tier="$(detect_soc_tier "$_plat" "$_soc")"

log_msg "=== OnePlus Wild Per-SoC Tuner v1.1.0 ==="
log_msg "Time: $(date 2>/dev/null || true)"
log_msg "Model: $_model | Platform: $_plat | SoC: $_soc | Policies: $(count_cpufreq_policies)"
log_msg "Detected Tier: $_tier | Profile: ${PROFILE:-balanced}"

[ "${ENABLE_UCLAMP:-1}" = "1" ] && apply_uclamp_tier "$_tier" "${PROFILE:-balanced}"
[ "${ENABLE_RT_UCLAMP:-1}" = "1" ] && apply_rt_uclamp_tier "$_tier" "${PROFILE:-balanced}"
[ "${ENABLE_SCHEDUTIL:-1}" = "1" ] && apply_schedutil_tier "$_tier" "${PROFILE:-balanced}"
[ "${ENABLE_NET_PACING:-1}" = "1" ] && apply_net_pacing
[ "${ENABLE_VM_TUNING:-1}" = "1" ] && apply_vm_tuning "$_tier"
[ "${ENABLE_MGLRU:-1}" = "1" ] && apply_mglru_tuning "${PROFILE:-balanced}"
[ "${ENABLE_QUIET_OVERHEAD:-1}" = "1" ] && apply_quiet_overhead
[ "${REDUCE_RADIO_SCANS:-1}" = "1" ] && apply_radio_scan_reduction
apply_zram_algo "${ZRAM_COMP_ALGO:-keep}"
apply_wakelock_controls "${WAKELOCK_FALLBACK_MS:-0}" "${WAKELOCK_BLOCKLIST:-}"
apply_oplus_bypass_charging "${OPLUS_BYPASS_CHARGING:-0}"

log_msg "=== Completed cleanly (zero background daemon) ==="
exit 0
