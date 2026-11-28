#!/usr/bin/env bash
set -e
sed -i 's/compress\/mode=0/compress\/mode=1/g; s/compress\/lossy_quality=0\.[0-9]*/compress\/lossy_quality=0.82/g' /root/ms_build/assets/campaign/*/*.import
bash /root/run_dep.sh