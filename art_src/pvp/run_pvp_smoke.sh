cd /root/ms_build
timeout 90 /opt/godot472/Godot_v4.7.2-stable_linux.arm64 --headless --path . --script res://smoke_pvp.gd > /root/smoke_pvp.log 2>&1
echo EXIT=$?
grep -vE 'WARNING|at: |GODOT_SILENCE|Godot Engine' /root/smoke_pvp.log | head -100
rm -f smoke_pvp.gd smoke_pvp.gd.uid
