# Local Fork Hardening & Per-SoC Patches

These patches are applied **after** all upstream `WildKernels/kernel_patches` patches
(nothing upstream is removed). Every patch here is strictly GKI KMI/ABI-safe
(zero exported struct layout modifications) and scoped by layer:

1. `patches/common/` — ABI-safe bug fixes and stability hardening for all devices & KMIs.
2. `patches/common-nobbr/` — Fix applied only when `bbr=false && bbr3=false` (where upstream `force_tcp_nodelay.patch` runs).
3. `patches/soc/<soc_tier>/` — Silicon-topology-aware tuning (e.g., `oryon_2cluster` for non-DSU dual-12MB-L2 Qualcomm Oryon chips: SM8750/SM8850/SM8845/SM8975).
4. `patches/soc/<soc_tier>/<kernel_ver>/` — Kernel-version-specific variants within a silicon tier.
5. `patches/kmi/<android_ver>-<kernel_ver>/` — Optional KMI-specific patches.
6. `patches/branch/<soc_branch>/` — Optional single-branch overrides (e.g., `sm8750`).
