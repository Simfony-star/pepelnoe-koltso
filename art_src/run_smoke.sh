cd /root/ms_build
G=/opt/godot472/Godot_v4.7.2-stable_linux.arm64
$G --headless --path . --import --quit 2>&1 | grep -iE 'error|parse' | head
$G --headless --path . --script res://smoke_tank_spin.gd 2>&1 | grep -E 'settled|drift|plan|SMOKE|ERROR|SCRIPT|error' | head -20
rm -f smoke_tank_spin.gd smoke_tank_spin.gd.uid
