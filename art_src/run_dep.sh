G=/opt/godot472/Godot_v4.7.2-stable_linux.arm64
W=/var/www/html/games/pepelnoe-koltso
cd /root/ms_build
rm -f smoke_zaryadye.gd
$G --headless --path . --import --quit 2>&1 | grep -iE 'error|parse' | head -20
echo IMPORT_CHECKED
$G --headless --path . --export-pack Web /root/ms_export/game.pck 2>&1 | grep -iE 'error' | head
H=$(sha256sum /root/ms_export/game.pck | cut -c1-16)
N=moscow-$H.pck
S=$(stat -c %s /root/ms_export/game.pck)
cp /root/ms_export/game.pck $W/$N
gzip -9kf $W/$N
OLD=$(grep -o 'mainPack": "[^"]*' $W/index.html | head -1 | sed 's/.*"//')
sed -i "s/$OLD/$N/g; s/\"$N\": *[0-9]*/\"$N\":$S/" $W/index.html
grep -o 'mainPack[^,]*' $W/index.html | head -2
grep -o 'fileSizes":{[^}]*}' $W/index.html | head -2
echo $N > /root/ms_export/last_name.txt; echo $S > /root/ms_export/last_size.txt
curl -sI --compressed https://amvfeed.com/games/pepelnoe-koltso/$N | grep -iE 'HTTP|content-encoding'
echo DONE $N $S