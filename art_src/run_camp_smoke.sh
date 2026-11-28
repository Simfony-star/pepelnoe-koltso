#!/usr/bin/env bash
set -e
cd /root/ms_build
G=/opt/godot472/Godot_v4.7.2-stable_linux.arm64
$G --headless --path . --import --quit > /tmp/imp_camp.log 2>&1
grep -iE 'SCRIPT ERROR|Parse Error' /tmp/imp_camp.log | head -20 || true
echo IMPORT_DONE
timeout 90 $G --headless --path . --script smoke_campaign.gd > /tmp/smoke_camp.log 2>&1 || true
grep -iE 'SCRIPT ERROR|Parse Error|Assertion failed|ERROR:' /tmp/smoke_camp.log | head -20 || true
grep -E 'SMOKE_CAMPAIGN_OK' /tmp/smoke_camp.log || tail -n 20 /tmp/smoke_camp.log