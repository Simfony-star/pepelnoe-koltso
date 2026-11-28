cd /root/ms_build
timeout 60 /opt/godot472/Godot_v4.7.2-stable_linux.arm64 --headless --path . --import --quit >/dev/null 2>&1
timeout 60 /opt/godot472/Godot_v4.7.2-stable_linux.arm64 --headless --path . --script res://smoke_colors.gd > /root/smoke_colors.log 2>&1
grep -vE 'WARNING|at: |GODOT_SILENCE|Godot Engine' /root/smoke_colors.log | head -30
rm -f smoke_colors.gd smoke_colors.gd.uid
