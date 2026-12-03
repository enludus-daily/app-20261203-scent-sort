#!/usr/bin/env python3
"""ひかりの調香室のアイコン：窓の光の白い地、金のふたの香水瓶に 3 つの香りの層（白檀・ローズ・レモン）（1024x1024、透過なし）。
PIL を使わず、標準ライブラリだけで PNG を書く。"""
import os, struct, zlib, math

S = 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "App", "Resources", "Assets.xcassets", "AppIcon.appiconset", "AppIcon.png")

def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))

def rrect(x, y, cx, cy, hw, hh, r):
    # 角丸の長方形の符号付き距離
    qx, qy = abs(x - cx) - hw + r, abs(y - cy) - hh + r
    return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r

wall_top, wall_bot = (255, 246, 228), (250, 246, 240)
marble = (240, 235, 228)
glass = (170, 160, 182)
wood, rose, lemon = (194, 153, 117), (240, 163, 184), (245, 214, 112)
gold, goldd = (176, 140, 87), (133, 99, 51)
BCX, BCY, BHW, BHH, BR = 512, 610, 250, 270, 120
rows = []
for y in range(S):
    row = bytearray([0])
    for x in range(S):
        c = mix(wall_top, wall_bot, y / S)
        # 斜めの光
        if 0 < (x - y * 0.45) % 420 < 120:
            c = mix(c, (255, 255, 255), 0.25)
        if y > 860:
            c = marble
        # 影
        dsh = ((x - 512) / 300) ** 2 + ((y - 885) / 30) ** 2
        if dsh < 1:
            c = mix(c, (60, 48, 66), 0.12 * (1 - dsh))
        d = rrect(x, y, BCX, BCY, BHW, BHH, BR)
        if d < 0:
            inner = rrect(x, y, BCX, BCY, BHW - 18, BHH - 18, BR - 18)
            if inner < 0:
                top = BCY - BHH + 18
                h = (2 * BHH - 36)
                t = (y - top) / h
                if t > 0.68:
                    c = wood
                elif t > 0.42:
                    c = rose
                elif t > 0.17:
                    c = lemon
                else:
                    c = (252, 250, 247)
                # 層の境目のにじみ
                for edge, below in ((0.68, wood), (0.42, rose)):
                    if 0 < edge - t < 0.04:
                        c = mix(c, below, (0.04 - (edge - t)) / 0.04 * 0.6)
                # つや
                if abs(x - (BCX - 150)) < 18 and BCY - 180 < y < BCY + 160:
                    c = mix(c, (255, 255, 255), 0.55)
            else:
                c = mix(c, glass, 0.55)
        # 首
        if rrect(x, y, 512, 318, 70, 34, 10) < 0:
            c = mix((250, 248, 245), glass, 0.35)
        # 金のふた
        cap = rrect(x, y, 512, 236, 104, 58, 18)
        if cap < 0:
            t = abs(x - 512) / 104
            c = mix(gold, goldd, t ** 1.5)
            if abs(x - 470) < 12:
                c = mix(c, (255, 240, 200), 0.5)
        row += bytes(int(max(0, min(255, v))) for v in c)
    rows.append(bytes(row))

def chunk(t, data):
    return struct.pack(">I", len(data)) + t + data + struct.pack(">I", zlib.crc32(t + data) & 0xffffffff)

png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", S, S, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b"")
open(OUT, "wb").write(png)
print("wrote", OUT)
