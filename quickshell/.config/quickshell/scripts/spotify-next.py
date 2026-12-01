#!/usr/bin/python3
"""The track Spotify plays next, for the media sheet (UpNext.qml).

Spotify runs with a local debugging port (the theme's live reload, spotify/hook), and through it
Spicetify's queue can be read. Prints one JSON object: {"title", "artist", "art"}, or {} when
nothing follows or Spotify cannot be reached. Nothing leaves the machine.
"""
import base64
import json
import os
import socket
import struct
import sys
import urllib.request

PORT = 9222
EXPRESSION = """(() => {
  const next = (Spicetify.Queue && Spicetify.Queue.nextTracks || []).find(t => t.contextTrack && t.contextTrack.metadata);
  if (!next) return {};
  const m = next.contextTrack.metadata, img = m.image_url || '';
  return {title: m.title || '', artist: m.artist_name || '',
          art: img.startsWith('spotify:image:') ? 'https://i.scdn.co/image/' + img.slice(14) : ''};
})()"""


def page():
    with urllib.request.urlopen(f"http://127.0.0.1:{PORT}/json/list", timeout=2) as response:
        targets = json.load(response)
    return next(t["webSocketDebuggerUrl"] for t in targets if t.get("type") == "page" and "xpui" in t.get("url", ""))


def evaluate(url, expression):
    hostport = url.split("/")[2]
    host, port = hostport.split(":")
    path = "/" + "/".join(url.split("/")[3:])
    with socket.create_connection((host, int(port)), timeout=3) as s:
        key = base64.b64encode(os.urandom(16)).decode()
        s.sendall(f"GET {path} HTTP/1.1\r\nHost: {hostport}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
                  f"Sec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n".encode())
        head = b""
        while b"\r\n\r\n" not in head:
            chunk = s.recv(1)
            if not chunk:
                raise OSError("handshake closed")
            head += chunk
        payload = json.dumps({"id": 1, "method": "Runtime.evaluate",
                              "params": {"expression": expression, "returnByValue": True}}).encode()
        mask = os.urandom(4)
        n = len(payload)
        header = bytes([0x81]) + (bytes([0x80 | n]) if n < 126 else bytes([0x80 | 126]) + struct.pack(">H", n))
        s.sendall(header + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(payload)))

        def read(k):
            data = b""
            while len(data) < k:
                chunk = s.recv(k - len(data))
                if not chunk:
                    raise OSError("socket closed")
                data += chunk
            return data

        while True:
            h = read(2)
            n = h[1] & 0x7F
            if n == 126:
                n = struct.unpack(">H", read(2))[0]
            elif n == 127:
                n = struct.unpack(">Q", read(8))[0]
            try:
                message = json.loads(read(n))
            except ValueError:
                continue
            if message.get("id") == 1:
                return message.get("result", {}).get("result", {}).get("value") or {}


def main():
    try:
        result = evaluate(page(), EXPRESSION)
    except (OSError, ValueError, StopIteration):
        result = {}
    print(json.dumps(result if isinstance(result, dict) else {}, ensure_ascii=False))


if __name__ == "__main__":
    sys.exit(main())
