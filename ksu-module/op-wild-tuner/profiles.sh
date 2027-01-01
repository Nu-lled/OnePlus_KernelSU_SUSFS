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
      # Distinguish SM8650 (4 policies) vs SM7675 (3 policies) by live cpufreq policy count
      if [ "$_policies" -ge 4 ]; then
        printf 'qcom_4cluster'
      else
        printf 'qcom_3cluster'
      fi
      return
      ;;
    *blair*:*|*sm6375*:*|*:*sm6375*)
      printf 'qcom_2cluster'
      return
      ;;
    *mt6989*:*|*mt6991*:*|*mt6993*:*|*:*mt6989*|*:*mt6991*|*:*mt6993*|*:*dimensity9300*|*:*dimensity9400*|*:*dimensity9500*)
      printf 'mtk_allbig'
      return
      ;;
    *mt6983*:*|*mt6897*:*|*mt6895*:*|*mt6878*:*|*mt6835*:*|*mt6833*:*|*mt6789*:*|*:*mt6983*|*:*mt6897*|*:*mt6895*|*:*mt6878*|*:*mt6835*|*:*mt6833*|*:*mt6789*)
      printf 'mtk_biglittle'
      return
      ;;
  esac

  # Topology fallback when platform prop is unrecognized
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

  # Base balanced values per silicon tier (percentages for Android /dev/cpuctl)
  case "$_tier" in
    oryon_2cluster)
      # Dual 12MB-L2 Oryon (6x Oryon-L + 2x Oryon-P): keep background strictly on Cluster 0 low OPPs
      BG_MAX=25
      SYSBG_MAX=40
      TOP_MIN=5
      FG_MAX="max"
      ;;
    qcom_4cluster)
      # 4-cluster DynamIQ (SM8650/SM8550/SM8735): hold background on efficiency / low-OPP cluster
      BG_MAX=20
      SYSBG_MAX=35
      TOP_MIN=5
      FG_MAX="max"
      ;;
    qcom_3cluster)
      # 3-cluster DynamIQ (SM8450/SM8475/SM7675/SM8635/SM7635/SM7550)
      BG_MAX=20
      SYSBG_MAX=35
      TOP_MIN=5
      FG_MAX="max"
      ;;
    qcom_2cluster)
      # 2-cluster midrange (SM6375: 2x A78 + 6x A55)
      BG_MAX=25
      SYSBG_MAX=40
      TOP_MIN=10
      FG_MAX="max"
      ;;
    mtk_allbig)
      # All-big Dimensity 9300/9400/9500 (no A5xx little cores): tight cap prevents X4/X925 wakeups
      BG_MAX=20
      SYSBG_MAX=35
      TOP_MIN=5
      FG_MAX="max"
      ;;
    mtk_biglittle|*)
      BG_MAX=20
      SYSBG_MAX=35
      TOP_MIN=5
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

apply_schedutil_tier() {
  _tier="$1"
  _profile="${2:-balanced}"
  log_msg "--- Applying schedutil rate limits (tier=$_tier, profile=$_profile) ---"

  _idx=0
  for _pol in "$SYSFS_ROOT"/devices/system/cpu/cpufreq/policy*; do
    [ -d "$_pol" ] || continue
    _rl="$_pol/schedutil/rate_limit_us"
    [ -e "$_rl" ] || { _idx=$((_idx + 1)); continue; }

    # Slightly calmer down-rate on prime/highest cluster to avoid OPP chatter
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
  log_msg "--- Applying TCP congestion control & pacing qdisc ---"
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

apply_wakelock_param() {
  _ms="${1:-0}"
  _node="$SYSFS_ROOT/module/wakelock/parameters/wakelock_fallback_timeout_ms"
  if [ -e "$_node" ]; then
    log_msg "--- Applying wakelock fallback parameter (${_ms} ms) ---"
    write_val "$_node" "$_ms"
  fi
}
