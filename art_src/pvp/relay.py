#!/usr/bin/env python3
"""Pepelnoe Koltso PvP relay: stdlib-only RFC 6455 WebSocket server.

Listens on 127.0.0.1:8765, pairs players (quick match or 4-char room code)
and forwards cmd/snap/ev frames between the two peers of a room.
"""
import asyncio
import base64
import hashlib
import json
import os
import random
import struct
import time

HOST = "127.0.0.1"
PORT = int(os.environ.get("PVP_PORT", "8765"))
MAX_FRAME = 512 * 1024
ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

clients = set()
rooms = {}
quick_queue = []


class Client:
    def __init__(self, reader, writer):
        self.reader = reader
        self.writer = writer
        self.room = None
        self.team = -1
        self.name = "Игрок"
        self.faction = 0
        self.alive = True
        self.last = time.time()

    async def send_text(self, text):
        if not self.alive:
            return
        data = text.encode("utf-8")
        n = len(data)
        if n < 126:
            head = struct.pack("!BB", 0x81, n)
        elif n < 65536:
            head = struct.pack("!BBH", 0x81, 126, n)
        else:
            head = struct.pack("!BBQ", 0x81, 127, n)
        try:
            self.writer.write(head + data)
            await self.writer.drain()
        except Exception:
            self.alive = False

    async def send(self, obj):
        await self.send_text(json.dumps(obj, ensure_ascii=False, separators=(",", ":")))

    async def send_ctrl(self, opcode, payload=b""):
        try:
            self.writer.write(struct.pack("!BB", 0x80 | opcode, len(payload)) + payload)
            await self.writer.drain()
        except Exception:
            self.alive = False


async def read_frame(reader):
    head = await reader.readexactly(2)
    b1, b2 = head
    opcode = b1 & 0x0F
    masked = b2 & 0x80
    n = b2 & 0x7F
    if n == 126:
        n = struct.unpack("!H", await reader.readexactly(2))[0]
    elif n == 127:
        n = struct.unpack("!Q", await reader.readexactly(8))[0]
    if n > MAX_FRAME:
        raise ValueError("frame too large")
    mask = await reader.readexactly(4) if masked else b""
    payload = await reader.readexactly(n) if n else b""
    if masked and n:
        payload = bytes(b ^ mask[i % 4] for i, b in enumerate(payload)) if n < 256 else _unmask(payload, mask)
    return (b1 & 0x80) != 0, opcode, payload


def _unmask(payload, mask):
    # Fast XOR for big frames.
    reps = (len(payload) + 3) // 4
    key = int.from_bytes((mask * reps)[: len(payload)], "big")
    return (int.from_bytes(payload, "big") ^ key).to_bytes(len(payload), "big")


def new_code():
    for _ in range(200):
        code = "".join(random.choice(ALPHABET) for _ in range(4))
        if code not in rooms:
            return code
    raise RuntimeError("no room codes left")


def peer_of(c):
    r = c.room
    if r is None:
        return None
    other = r["guest"] if r["host"] is c else r["host"]
    return other if other is not None and other.alive else None


async def pair(host, guest, code=None):
    code = code or new_code()
    room = {"code": code, "host": host, "guest": guest}
    rooms[code] = room
    host.room = room
    guest.room = room
    host.team = 0
    guest.team = 1
    info = {"t": "matched", "code": code, "f0": host.faction, "f1": guest.faction,
            "n0": host.name, "n1": guest.name}
    await host.send(dict(info, team=0))
    await guest.send(dict(info, team=1))


async def detach(c, notify=True):
    if c in quick_queue:
        quick_queue.remove(c)
    room = c.room
    c.room = None
    c.team = -1
    if room is None:
        return
    other = room["guest"] if room["host"] is c else room["host"]
    if room["host"] is c:
        room["host"] = None
    else:
        room["guest"] = None
    if other is not None and other.alive and other.room is room:
        if notify:
            await other.send({"t": "peer_left"})
        other.room = None
        other.team = -1
    if rooms.get(room["code"]) is room:
        del rooms[room["code"]]


def clean_name(v):
    s = str(v or "").strip()[:20]
    return s or "Игрок"


async def handle(c, text):
    try:
        msg = json.loads(text)
    except Exception:
        return
    t = msg.get("t")
    if t == "ping":
        await c.send({"t": "pong"})
    elif t == "quick":
        await detach(c, False)
        c.faction = 1 if int(msg.get("faction", 0)) == 1 else 0
        c.name = clean_name(msg.get("name"))
        quick_queue[:] = [q for q in quick_queue if q.alive and q is not c]
        if quick_queue:
            host = quick_queue.pop(0)
            await pair(host, c)
        else:
            quick_queue.append(c)
            await c.send({"t": "waiting", "mode": "quick", "online": len(clients)})
    elif t == "create":
        await detach(c, False)
        c.faction = 1 if int(msg.get("faction", 0)) == 1 else 0
        c.name = clean_name(msg.get("name"))
        code = new_code()
        room = {"code": code, "host": c, "guest": None}
        rooms[code] = room
        c.room = room
        c.team = 0
        await c.send({"t": "created", "code": code, "team": 0})
    elif t == "join":
        await detach(c, False)
        c.faction = 1 if int(msg.get("faction", 0)) == 1 else 0
        c.name = clean_name(msg.get("name"))
        code = str(msg.get("code", "")).strip().upper()
        room = rooms.get(code)
        if room and room["host"] is not None and room["host"].alive and room["guest"] is None:
            host = room["host"]
            del rooms[code]
            await pair(host, c, code)
        else:
            await c.send({"t": "error", "msg": "Комната не найдена или уже занята"})
    elif t == "leave":
        await detach(c, True)
    elif t == "chat":
        txt = str(msg.get("text", "")).strip()[:140]
        if not txt or c.room is None:
            return
        out = {"t": "chat", "from": c.team, "text": txt}
        for p in (c, peer_of(c)):
            if p is not None:
                await p.send(out)
    elif t in ("cmd", "snap", "ev"):
        p = peer_of(c)
        if p is not None:
            await p.send_text(text)


async def serve(reader, writer):
    c = Client(reader, writer)
    try:
        raw = await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"), timeout=10)
        headers = {}
        for line in raw.decode("latin-1").split("\r\n")[1:]:
            if ":" in line:
                k, v = line.split(":", 1)
                headers[k.strip().lower()] = v.strip()
        key = headers.get("sec-websocket-key")
        if not key:
            writer.write(b"HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\n\r\n")
            await writer.drain()
            return
        acc = base64.b64encode(hashlib.sha1((key + GUID).encode()).digest()).decode()
        resp = ("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\n"
                "Connection: Upgrade\r\nSec-WebSocket-Accept: %s\r\n\r\n" % acc)
        writer.write(resp.encode())
        await writer.drain()
        clients.add(c)
        buf = b""
        while True:
            fin, opcode, payload = await read_frame(reader)
            c.last = time.time()
            if opcode == 0x8:
                await c.send_ctrl(0x8)
                break
            if opcode == 0x9:
                await c.send_ctrl(0xA, payload)
                continue
            if opcode == 0xA:
                continue
            if opcode in (0x1, 0x0):
                buf += payload
                if fin:
                    text = buf.decode("utf-8", "replace")
                    buf = b""
                    await handle(c, text)
    except (asyncio.IncompleteReadError, ConnectionError, asyncio.TimeoutError, ValueError):
        pass
    except Exception as e:  # keep the relay alive
        print("client error:", repr(e), flush=True)
    finally:
        c.alive = False
        clients.discard(c)
        try:
            await detach(c, True)
        except Exception:
            pass
        try:
            writer.close()
        except Exception:
            pass


async def main():
    server = await asyncio.start_server(serve, HOST, PORT, limit=MAX_FRAME * 2)
    print("relay listening on %s:%d" % (HOST, PORT), flush=True)
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    asyncio.run(main())
