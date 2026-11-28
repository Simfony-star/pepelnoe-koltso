import asyncio, base64, json, os, ssl, struct, sys

URL_HOST = sys.argv[1] if len(sys.argv) > 1 else "amvfeed.com"
URL_PORT = int(sys.argv[2]) if len(sys.argv) > 2 else 443
USE_TLS = (URL_PORT == 443)
PATH = sys.argv[3] if len(sys.argv) > 3 else "/games/pepelnoe-koltso/ws"


class WS:
    async def connect(self):
        ctx = ssl.create_default_context() if USE_TLS else None
        self.r, self.w = await asyncio.open_connection(URL_HOST, URL_PORT, ssl=ctx, server_hostname=URL_HOST if USE_TLS else None)
        key = base64.b64encode(os.urandom(16)).decode()
        self.w.write(("GET %s HTTP/1.1\r\nHost: %s\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
                      "Sec-WebSocket-Key: %s\r\nSec-WebSocket-Version: 13\r\n\r\n" % (PATH, URL_HOST, key)).encode())
        await self.w.drain()
        head = await self.r.readuntil(b"\r\n\r\n")
        assert b"101" in head.split(b"\r\n")[0], head[:100]

    async def send(self, obj):
        data = json.dumps(obj).encode()
        mask = os.urandom(4)
        n = len(data)
        if n < 126:
            h = struct.pack("!BB", 0x81, 0x80 | n)
        elif n < 65536:
            h = struct.pack("!BBH", 0x81, 0x80 | 126, n)
        else:
            h = struct.pack("!BBQ", 0x81, 0x80 | 127, n)
        self.w.write(h + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(data)))
        await self.w.drain()

    async def recv(self, timeout=5):
        async def _r():
            b1, b2 = await self.r.readexactly(2)
            n = b2 & 0x7F
            if n == 126:
                n = struct.unpack("!H", await self.r.readexactly(2))[0]
            elif n == 127:
                n = struct.unpack("!Q", await self.r.readexactly(8))[0]
            return json.loads((await self.r.readexactly(n)).decode())
        return await asyncio.wait_for(_r(), timeout)

    async def close(self):
        self.w.close()


async def main():
    ok = True
    a, b = WS(), WS()
    await a.connect(); await b.connect()
    # private room
    await a.send({"t": "create", "faction": 0, "name": "Alice"})
    created = await a.recv()
    print("created", created)
    code = created["code"]
    await b.send({"t": "join", "code": code.lower(), "faction": 1, "name": "Bob"})
    ma, mb = await a.recv(), await b.recv()
    print("matched", ma, mb)
    ok &= ma["t"] == "matched" and ma["team"] == 0 and mb["team"] == 1 and ma["f1"] == 1
    big = {"t": "snap", "x": "y" * 70000}
    await a.send(big)
    got = await b.recv()
    ok &= got["t"] == "snap" and len(got["x"]) == 70000
    await b.send({"t": "cmd", "a": "move", "cell": [3, 4]})
    got = await a.recv()
    ok &= got.get("a") == "move"
    await a.send({"t": "ev", "k": "boom"})
    ok &= (await b.recv()).get("k") == "boom"
    await b.send({"t": "chat", "text": "GG WP!"})
    ca, cb = await a.recv(), await b.recv()
    ok &= ca["from"] == 1 and cb["text"] == "GG WP!"
    await a.send({"t": "ping"})
    ok &= (await a.recv())["t"] == "pong"
    await b.close()
    left = await a.recv()
    print("left", left)
    ok &= left["t"] == "peer_left"
    # join bad code
    c = WS(); await c.connect()
    await c.send({"t": "join", "code": "ZZZZ", "faction": 0})
    err = await c.recv()
    ok &= err["t"] == "error"
    # quick match
    await a.send({"t": "quick", "faction": 0, "name": "Q1"})
    w = await a.recv()
    ok &= w["t"] == "waiting"
    await c.send({"t": "quick", "faction": 0, "name": "Q2"})
    qa, qc = await a.recv(), await c.recv()
    print("quick", qa, qc)
    ok &= qa["t"] == "matched" and qc["team"] == 1 and qa["f0"] == 0 and qc["f1"] == 0
    await a.close(); await c.close()
    print("RELAY_TEST_OK" if ok else "RELAY_TEST_FAIL")
    sys.exit(0 if ok else 1)

asyncio.run(main())
