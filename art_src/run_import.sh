cd /root/ms_build
/opt/godot472/Godot_v4.7.2-stable_linux.arm64 --headless --path . --import --quit 2>&1 | grep -E 'ERROR|SCRIPT ERROR|Parse Error' | head -40
echo IMPORT_DONE
