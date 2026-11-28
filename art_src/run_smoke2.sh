cd /root/ms_build
/opt/godot472/Godot_v4.7.2-stable_linux.arm64 --headless --path . --script res://smoke_tank_spin.gd 2>&1 | grep -E '^u|settled|drift|base|SMOKE|ERROR'
rm -f smoke_tank_spin.gd smoke_tank_spin.gd.uid
