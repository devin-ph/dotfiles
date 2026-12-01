#!/usr/bin/env python3
"""The colours of a track's artwork, for ArtTone: art-tone.py URL.

Prints one JSON line, {"url": URL, "colors": [["#rrggbb", share], ...]}: eight median-cut
colours of the cover with the share of the picture each covers (empty when the cover cannot be
read). file:// covers are read in place; http(s) ones are fetched. Each answer is cached under
~/.cache/quickshell/art by the URL's sha1, so a cover is fetched and read once; entries unused for
30 days are removed. UpNext calls it ahead of time for the next track's cover.
"""
import hashlib
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request

from PIL import Image

CACHE = os.path.join(os.path.expanduser("~"), ".cache", "quickshell", "art")


def colours(path):
    with Image.open(path) as image:
        image = image.convert("RGB")
        image.thumbnail((64, 64))
        quantized = image.quantize(colors=8, method=Image.Quantize.MEDIANCUT)
        palette = quantized.getpalette()
        counts = quantized.getcolors() or []
    total = sum(count for count, _ in counts) or 1
    out = []
    for count, index in sorted(counts, reverse=True):
        r, g, b = palette[index * 3:index * 3 + 3]
        out.append(["#%02x%02x%02x" % (r, g, b), round(count / total, 4)])
    return out


def cache_key(url):
    # Spotify serves one cover in several sizes (ab67616d + a size code + the image's id): one
    # entry for all, so Up next's small cover warms the cache for the track that follows.
    return re.sub(r"^https://i\.scdn\.co/image/ab67616d0000[0-9a-f]{4}", "spotify-cover:", url)


def answer(url):
    os.makedirs(CACHE, exist_ok=True)
    key = os.path.join(CACHE, hashlib.sha1(cache_key(url).encode()).hexdigest()[:20] + ".json")
    try:
        with open(key) as cached:
            os.utime(key)
            return json.load(cached)
    except (OSError, ValueError):
        pass
    parsed = urllib.parse.urlparse(url)
    if parsed.scheme == "file":
        found = colours(urllib.parse.unquote(parsed.path))
    elif parsed.scheme in ("http", "https"):
        request = urllib.request.Request(url, headers={"User-Agent": "quickshell-art/1.0"})
        with urllib.request.urlopen(request, timeout=8) as response:
            data = response.read()
        part = key + ".part"
        with open(part, "wb") as image:
            image.write(data)
        try:
            found = colours(part)
        finally:
            os.remove(part)
    else:
        return []
    with open(key + ".tmp", "w") as out:
        json.dump(found, out)
    os.replace(key + ".tmp", key)
    return found


def prune():
    cutoff = time.time() - 30 * 86400
    for name in os.listdir(CACHE) if os.path.isdir(CACHE) else []:
        path = os.path.join(CACHE, name)
        try:
            if os.path.getmtime(path) < cutoff:
                os.remove(path)
        except OSError:
            pass


def main():
    url = sys.argv[1] if len(sys.argv) > 1 else ""
    try:
        found = answer(url) if url else []
    except Exception:
        # Not cached: the next try may succeed.
        found = []
    print(json.dumps({"url": url, "colors": found}))
    prune()


if __name__ == "__main__":
    main()
