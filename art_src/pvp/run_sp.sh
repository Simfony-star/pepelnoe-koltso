cd /root/ms_build
timeout 90 /opt/godot472/Godot_v4.7.2-stable_linux.arm64 --headless --path . --script res://smoke_sp.gd > /root/smoke_sp.log 2>&1
echo EXIT=$?
grep -E 'SCRIPT ERROR|ERROR|sp units|SMOKE' /root/smoke_sp.log | head -30
rm -f smoke_sp.gd smoke_sp.gd.uid smoke_pvp.gd smoke_pvp.gd.uid
