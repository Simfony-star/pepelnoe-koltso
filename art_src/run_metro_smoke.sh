#!/usr/bin/env bash
set -e
cd /root/ms_build
G=/opt/godot472/Godot_v4.7.2-stable_linux.arm64
$G --headless --path . --import --quit > /tmp/imp_metro.log 2>&1
grep -iE 'SCRIPT ERROR|Parse Error' /tmp/imp_metro.log | head -20 || true
echo IMPORT_DONE
timeout 90 $G --headless --path . --script smoke_metro.gd > /tmp/smoke_metro.log 2>&1 || true
grep -iE 'SCRIPT ERROR|Parse Error|Assertion failed|ERROR:' /tmp/smoke_metro.log | head -20 || true
grep -E 'SMOKE_METRO_OK' /tmp/smoke_metro.log || tail -n 20 /tmp/smoke_metro.log