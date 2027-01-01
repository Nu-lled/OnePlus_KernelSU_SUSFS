#!/system/bin/sh
ui_print "- Installing OnePlus Wild Per-SoC Tuner v1.1.0"
ui_print "- Zero-daemon, SCX-aware post-boot tuner (fully reversible)"
ui_print "- User config persists at: /data/adb/op_wild_tuner.conf"
ui_print "- Boot log written to:     /data/adb/op_wild_tuner.log"
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/profiles.sh" 0 0 0644
set_perm "$MODPATH/config.sh" 0 0 0644
