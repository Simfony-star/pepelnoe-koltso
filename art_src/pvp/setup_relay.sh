set -e
mkdir -p /opt/pepelnoe-pvp
cp /root/relay.py /opt/pepelnoe-pvp/relay.py
cat > /etc/systemd/system/pepelnoe-pvp.service <<'EOF'
[Unit]
Description=Pepelnoe Koltso PvP relay
After=network.target

[Service]
ExecStart=/usr/bin/python3 /opt/pepelnoe-pvp/relay.py
Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable pepelnoe-pvp.service
systemctl restart pepelnoe-pvp.service
a2enmod proxy_wstunnel >/dev/null
CONF=/etc/apache2/sites-enabled/000-default.conf
if ! grep -q "pepelnoe-koltso/ws" "$CONF"; then
  cp "$CONF" /root/000-default.conf.bak
  python3 - <<'PY'
p = "/etc/apache2/sites-enabled/000-default.conf"
s = open(p).read()
add = """
\t# Pepelnoe Koltso PvP relay (WebSocket)
\tProxyPreserveHost On
\tProxyPass /games/pepelnoe-koltso/ws ws://127.0.0.1:8765/
\tProxyPassReverse /games/pepelnoe-koltso/ws ws://127.0.0.1:8765/
"""
i = s.rindex("</VirtualHost>")
s = s[:i] + add + s[i:]
open(p, "w").write(s)
PY
fi
apache2ctl configtest
systemctl reload apache2
sleep 1
systemctl is-active pepelnoe-pvp.service
echo RELAY_SETUP_DONE
