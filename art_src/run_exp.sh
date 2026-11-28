G=/opt/godot472/Godot_v4.7.2-stable_linux.arm64
mkdir -p /root/ms_export; cd /root/ms_build
$G --headless --path . --export-pack Web /root/ms_export/game.pck 2>&1 | tail -n 5
ls -l /root/ms_export/game.pck
grep -o 'moscow-[0-9a-f]*\.pck[^,}]*' /var/www/html/games/pepelnoe-koltso/index.html | head
grep -o 'mainPack[^,]*' /var/www/html/games/pepelnoe-koltso/index.html | head -3
grep -o 'fileSizes[^}]*}' /var/www/html/games/pepelnoe-koltso/index.html | head -3
