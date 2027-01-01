#!/system/bin/sh
# Topology detection and per-SoC tuning library (pure POSIX sh, zero bashisms).

SYSFS_ROOT="${SYSFS_ROOT:-/sys}"
PROC_ROOT="${PROC_ROOT:-/proc}"
CPUCTL_ROOT="${CPUCTL_ROOT:-/dev/cpuctl}"
LOG_FILE="${LOG_FILE:-/data/adb/op_wild_tuner.log}"

log_msg() {
  printf '%s\n' "$1" >> "$LOG_FILE"
}

write_val() {
  _path="$1"
  _val="$2"
  if [ ! -e "$_path" ]; then
    log_msg "[SKIP] missing: $_path"
    return 0
  fi
  if [ ! -w "$_path" ]; then
    chmod 0644 "$_path" 2>/dev/null || true
  fi
  _before="$(cat "$_path" 2>/dev/null | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
  if printf '%s' "$_val" > "$_path" 2>/dev/null; then
    _after="$(cat "$_path" 2>/dev/null | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
    log_msg "[OK] $_path: '$_before' -> '$_after' (req: '$_val')"
  else
    log_msg "[WARN] failed write: $_path <- '$_val'"
  fi
}

count_cpufreq_policies() {
  _n=0
  for _p in "$SYSFS_ROOT"/devices/system/cpu/cpufreq/policy*; do
    [ -d "$_p" ] && _n=$((_n + 1))
  done
  printf '%s' "$_n"
}

detect_soc_tier() {
  _plat="$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]')"
  _soc="$(printf '%s' "${2:-}" | tr '[:upper:]' '[:lower:]')"
  _policies="$(count_cpufreq_policies)"

  case "$_plat:$_soc" in
    *sun*:*|*canoe*:*|*hawi*:*|*sm8750*:*|*sm8850*:*|*sm8845*:*|*sm8975*|*:*sm8750*|*:*sm8850*|*:*sm8845*|*:*sm8975*)
      printf 'oryon_2cluster'
      return
      ;;
    *pineapple*:*sm8650*|*kalama*:*|*sm8650*:*|*sm8550*:*|*sm8735*:*|*sm8sg4*:*|*:*sm8650*|*:*sm8550*|*:*sm8735*)
      printf 'qcom_4cluster'
      return
      ;;
    *pineapple*:*sm7675*|*waipio*:*|*cliffs*:*|*vulcano*:*|*crow*:*|*sm8450*:*|*sm8475*:*|*sm8635*:*|*sm7675*:*|*sm7635*:*|*sm7550*|*:*sm8450*|*:*sm8475*|*:*sm8635*|*:*sm7675*|*:*sm7635*|*:*sm7550*)
      printf 'qcom_3cluster'
      return
      ;;
    *pineapple*:*)
      if [ "$_policies" -ge 4 ]; then
        printf 'qcom_4cluster'
      else
        printf 'qcom_3cluster'
      fi
      return
      ;;
    *blair*:*|*holi*:*|*sm6375*:*|*:*sm6375*)
      printf 'qcom_2cluster'
      return
      ;;
    *mt6989*:*|*mt6991*:*|*mt6993*:*|*:*mt6989*|*:*mt6991*|*:*mt6993*)
      printf 'mtk_allbig'
      return
      ;;
    *mt6983*:*|*mt6897*:*|*mt6895*:*|*mt6878*:*|*mt6835*:*|*mt6833*:*|*mt6789*:*|*:*mt6983*|*:*mt6897*|*:*mt6895*|*:*mt6878*|*:*mt6835*|*:*mt6833*|*:*mt6789*)
      printf 'mtk_biglittle'
      return
      ;;
  esac

  if [ "$_policies" -ge 4 ]; then
    printf 'qcom_4cluster'
  elif [ "$_policies" -eq 3 ]; then
    printf 'qcom_3cluster'
  else
    printf 'generic'
  fi
}

apply_uclamp_tier() {
  _tier="$1"
  _profile="${2:-balanced}"

  case "$_tier" in
    oryon_2cluster)
      BG_MAX=25
      SYSBG_MAX=40
      TOP_MIN=5
      FG_MAX="max"
      ;;
    qcom_4cluster|qcom_3cluster|mtk_allbig|mtk_biglittle|*)
      BG_MAX=20
      SYSBG_MAX=35
      TOP_MIN=5
      FG_MAX="max"
      ;;
    qcom_2cluster)
      BG_MAX=25
      SYSBG_MAX=40
      TOP_MIN=10
      FG_MAX="max"
      ;;
  esac

  case "$_profile" in
    battery)
      BG_MAX=$((BG_MAX > 5 ? BG_MAX - 5 : BG_MAX))
      SYSBG_MAX=$((SYSBG_MAX > 5 ? SYSBG_MAX - 5 : SYSBG_MAX))
      TOP_MIN=0
      ;;
    performance)
      BG_MAX=$((BG_MAX + 10))
      SYSBG_MAX=$((SYSBG_MAX + 15))
      TOP_MIN=$((TOP_MIN + 10))
      ;;
    balanced|*)
      ;;
  esac

  log_msg "--- Applying uclamp (tier=$_tier, profile=$_profile) ---"
  write_val "$CPUCTL_ROOT/background/cpu.uclamp.min" "0"
  write_val "$CPUCTL_ROOT/background/cpu.uclamp.max" "$BG_MAX"
  write_val "$CPUCTL_ROOT/system-background/cpu.uclamp.min" "0"
  write_val "$CPUCTL_ROOT/system-background/cpu.uclamp.max" "$SYSBG_MAX"
  write_val "$CPUCTL_ROOT/foreground/cpu.uclamp.min" "0"
  write_val "$CPUCTL_ROOT/foreground/cpu.uclamp.max" "$FG_MAX"
  write_val "$CPUCTL_ROOT/top-app/cpu.uclamp.min" "$TOP_MIN"
  write_val "$CPUCTL_ROOT/top-app/cpu.uclamp.max" "max"
}

apply_rt_uclamp_tier() {
  _tier="$1"
  _profile="${2:-balanced}"
  case "$_tier" in
    oryon_2cluster|mtk_allbig) _rt=384 ;;
    *)                         _rt=512 ;;
  esac
  case "$_profile" in
    battery)     _rt=$((_rt - 128)) ;;
    performance) _rt=$((_rt + 128)) ;;
    balanced|*)  ;;
  esac
  log_msg "--- Applying RT uclamp default floor ($_rt) ---"
  write_val "$PROC_ROOT/sys/kernel/sched_util_clamp_min_rt_default" "$_rt"
}

apply_schedutil_tier() {
  _tier="$1"
  _profile="${2:-balanced}"
  log_msg "--- Checking cpufreq governor (SCX-aware schedutil tuning) ---"
  _idx=0
  for _pol in "$SYSFS_ROOT"/devices/system/cpu/cpufreq/policy*; do
    [ -d "$_pol" ] || continue
    _gov="unknown"
    [ -r "$_pol/scaling_governor" ] && _gov="$(cat "$_pol/scaling_governor" 2>/dev/null | tr -d '\n\r ')"
    if [ "$_gov" != "schedutil" ] && [ "$_gov" != "unknown" ]; then
      log_msg "[SKIP] $_pol active governor is '$_gov' (SCX/custom preserved)"
      _idx=$((_idx + 1))
      continue
    fi
    _rl="$_pol/schedutil/rate_limit_us"
    if [ ! -e "$_rl" ]; then
      _idx=$((_idx + 1))
      continue
    fi
    if [ "$_tier" = "oryon_2cluster" ] && [ "$_idx" -ge 1 ]; then
      _val=4000
    elif [ "$_idx" -ge 2 ]; then
      _val=3000
    else
      _val=2000
    fi
    if [ "$_profile" = "battery" ]; then
      _val=$((_val + 1000))
    elif [ "$_profile" = "performance" ]; then
      _val=1000
    fi
    write_val "$_rl" "$_val"
    _idx=$((_idx + 1))
  done
}

apply_net_pacing() {
  log_msg "--- Applying TCP congestion control, pacing qdisc & mobile defaults ---"
  _avail_file="$PROC_ROOT/sys/net/ipv4/tcp_available_congestion_control"
  if [ -r "$_avail_file" ]; then
    _avail="$(cat "$_avail_file" 2>/dev/null || true)"
    case " $_avail " in
      *" bbr3 "*)
        write_val "$PROC_ROOT/sys/net/core/default_qdisc" "fq"
        write_val "$PROC_ROOT/sys/net/ipv4/tcp_congestion_control" "bbr3"
        write_val "$PROC_ROOT/sys/net/ipv4/tcp_ecn" "1"
        ;;
      *" bbr "*)
        write_val "$PROC_ROOT/sys/net/core/default_qdisc" "fq"
        write_val "$PROC_ROOT/sys/net/ipv4/tcp_congestion_control" "bbr"
        ;;
      *)
        log_msg "[SKIP] neither bbr3 nor bbr available in: $_avail"
        ;;
    esac
  fi
  write_val "$PROC_ROOT/sys/net/ipv4/tcp_slow_start_after_idle" "0"
  write_val "$PROC_ROOT/sys/net/ipv4/tcp_fastopen" "3"
  write_val "$PROC_ROOT/sys/net/ipv4/tcp_fin_timeout" "20"
  write_val "$PROC_ROOT/sys/net/ipv4/tcp_notsent_lowat" "131072"
}

apply_vm_tuning() {
  _tier="$1"
  log_msg "--- Applying VM & storage writeback tuning (tier=$_tier) ---"
  write_val "$PROC_ROOT/sys/vm/dirty_background_ratio" "5"
  write_val "$PROC_ROOT/sys/vm/dirty_ratio" "20"
  write_val "$PROC_ROOT/sys/vm/dirty_expire_centisecs" "1000"
  write_val "$PROC_ROOT/sys/vm/dirty_writeback_centisecs" "500"
  if [ -e "$SYSFS_ROOT/block/zram0" ]; then
    write_val "$PROC_ROOT/sys/vm/page-cluster" "0"
  fi
  if [ "$_tier" = "qcom_2cluster" ]; then
    write_val "$PROC_ROOT/sys/vm/vfs_cache_pressure" "60"
  fi
}

apply_mglru_tuning() {
  _profile="${1:-balanced}"
  _node="$SYSFS_ROOT/kernel/mm/lru_gen/min_ttl_ms"
  [ -e "$_node" ] || return 0
  case "$_profile" in
    battery)     _ttl=1500 ;;
    performance) _ttl=500 ;;
    balanced|*)  _ttl=1000 ;;
  esac
  log_msg "--- Applying MGLRU active working-set protection (${_ttl} ms) ---"
  write_val "$_node" "$_ttl"
}

apply_quiet_overhead() {
  log_msg "--- Silencing runtime tracing, schedstats & block iostats overhead ---"
  [ -e "$SYSFS_ROOT/kernel/tracing/tracing_on" ] && write_val "$SYSFS_ROOT/kernel/tracing/tracing_on" "0"
  [ -e "$SYSFS_ROOT/kernel/debug/tracing/tracing_on" ] && write_val "$SYSFS_ROOT/kernel/debug/tracing/tracing_on" "0"
  [ -e "$PROC_ROOT/sys/kernel/sched_schedstats" ] && write_val "$PROC_ROOT/sys/kernel/sched_schedstats" "0"
  for _q in "$SYSFS_ROOT"/block/sd*/queue/iostats "$SYSFS_ROOT"/block/mmcblk*/queue/iostats "$SYSFS_ROOT"/block/zram*/queue/iostats; do
    [ -e "$_q" ] && write_val "$_q" "0"
  done
}

apply_zram_algo() {
  _algo="${1:-keep}"
  [ "$_algo" = "keep" ] && return 0
  _zdir="$SYSFS_ROOT/block/zram0"
  [ -d "$_zdir" ] || return 0
  _avail="$(cat "$_zdir/comp_algorithm" 2>/dev/null || true)"
  case " $_avail " in
    *" $_algo "*|*"[$_algo]"*) ;;
    *)
      log_msg "[SKIP] ZRAM algo '$_algo' not supported (available: $_avail)"
      return 0
      ;;
  esac
  case "$_avail" in
    *"[$_algo]"*)
      log_msg "[OK] ZRAM already using '$_algo'"
      return 0
      ;;
  esac
  _size="$(cat "$_zdir/disksize" 2>/dev/null || printf '0')"
  if [ "$_size" -le 0 ] 2>/dev/null; then
    log_msg "[SKIP] ZRAM disksize is 0; leaving untouched"
    return 0
  fi
  log_msg "--- Switching ZRAM algorithm to $_algo (preserving disksize=$_size) ---"
  if swapoff /dev/block/zram0 2>/dev/null; then
    write_val "$_zdir/reset" "1"
    write_val "$_zdir/comp_algorithm" "$_algo"
    write_val "$_zdir/disksize" "$_size"
    mkswap /dev/block/zram0 >/dev/null 2>&1 && swapon /dev/block/zram0 >/dev/null 2>&1 || log_msg "[WARN] ZRAM re-enable failed"
  else
    log_msg "[SKIP] ZRAM swapoff skipped (in active use); keeping current algorithm"
  fi
}

apply_radio_scan_reduction() {
  log_msg "--- Reducing always-on Android BLE & Wi-Fi background scans ---"
  if command -v settings >/dev/null 2>&1; then
    settings put global ble_scan_always_enabled 0 2>/dev/null && log_msg "[OK] settings global ble_scan_always_enabled -> 0" || log_msg "[SKIP] settings ble_scan_always_enabled unavailable"
    settings put global wifi_scan_always_enabled 0 2>/dev/null && log_msg "[OK] settings global wifi_scan_always_enabled -> 0" || log_msg "[SKIP] settings wifi_scan_always_enabled unavailable"
  else
    log_msg "[SKIP] Android 'settings' CLI not available in this environment"
  fi
}

apply_wakelock_controls() {
  _ms="${1:-0}"
  _list="${2:-}"
  _node="$SYSFS_ROOT/module/wakelock/parameters/wakelock_fallback_timeout_ms"
  if [ -e "$_node" ]; then
    log_msg "--- Applying wakelock fallback parameter (${_ms} ms) ---"
    write_val "$_node" "$_ms"
  fi
  _bl="$SYSFS_ROOT/class/misc/boeffla_wakelock_blocker/wakelock_blocker"
  if [ -e "$_bl" ] && [ -n "$_list" ]; then
    log_msg "--- Applying opt-in kernel wakelock blocker list ---"
    write_val "$_bl" "$_list"
  fi
}

apply_oplus_bypass_charging() {
  _enable="${1:-0}"
  [ "$_enable" = "1" ] || return 0
  log_msg "--- Enabling Oplus charging bypass (user opt-in) ---"
  for _n in \
    "$SYSFS_ROOT/class/oplus_chg/battery/mmi_charging_enable" \
    "$SYSFS_ROOT/class/power_supply/battery/mmi_charging_enable"
  do
    if [ -e "$_n" ]; then
      write_val "$_n" "0"
      return 0
    fi
  done
  log_msg "[SKIP] Oplus charging bypass sysfs node not present on this device"
}
