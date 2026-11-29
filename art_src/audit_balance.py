import re
import os

ROOT = r"C:\Users\Simfony\Desktop\ms"
with open(os.path.join(ROOT, "scripts", "campaign_data.gd"), encoding="utf-8") as f:
    cd = f.read()

missions = re.split(r'\n\t\{\s*\n\t\t"id":', cd)[1:]
print("=== CAMPAIGN BALANCE (13 MISSIONS) ===")
for m in missions:
    mid = re.search(r'"([^"]+)"', m).group(1)
    mtype = re.search(r'"mission_type":\s*"([^"]+)"', m)
    diff = re.search(r'"difficulty":\s*(\d+)', m)
    bal = re.search(r'"balance":\s*\{([^\}]+)\}', m)
    print(f"{mid:4s} | d={diff.group(1) if diff else '?'} | {(mtype.group(1) if mtype else '?'):10s} | {bal.group(1).strip() if bal else ''}")

with open(os.path.join(ROOT, "scripts", "combat_sim.gd"), encoding="utf-8") as f:
    cs = f.read()

print("\n=== UNIT DPS & EFFICIENCY ===")
for m in re.finditer(r'"([a-z0-9_]+)":\{([^\}]+)\}', cs):
    k, body = m.group(1), m.group(2)
    if '"hp":' not in body:
        continue
    hp = float(re.search(r'"hp":([\d.]+)', body).group(1))
    dmg = float(re.search(r'"damage":([\d.]+)', body).group(1))
    cd_s = float(re.search(r'"cooldown":([\d.]+)', body).group(1))
    cost = float(re.search(r'"cost":([\d.]+)', body).group(1))
    fac = int(re.search(r'"faction":(\d+)', body).group(1))
    weap = re.search(r'"weapon":"([^"]+)"', body).group(1)
    dps = dmg / max(0.01, cd_s)
    eff = (hp * 0.08 + dps * 2.2) / max(1.0, cost) if cost > 0 else 0.0
    print(f"{k:14s} | f={fac} | cost={int(cost):4d} | hp={int(hp):4d} | dps={dps:5.1f} | weap={weap:6s} | eff={eff:.2f}")


from PIL import Image, ImageDraw
OUT = r"C:\Users\Simfony\.gemini\antigravity\brain\5b0d9c6e-7598-47c6-8093-6e9486cbdd17\stage3_balance_chart.png"
units = []
for m in re.finditer(r'"([a-z0-9_]+)":\{([^\}]+)\}', cs):
    k, b = m.group(1), m.group(2)
    if '"hp":' not in b or '"cost":0' in b:
        continue
    hp = float(re.search(r'"hp":([\d.]+)', b).group(1))
    dmg = float(re.search(r'"damage":([\d.]+)', b).group(1))
    cd = float(re.search(r'"cooldown":([\d.]+)', b).group(1))
    cost = float(re.search(r'"cost":([\d.]+)', b).group(1))
    fac = int(re.search(r'"faction":(\d+)', b).group(1))
    units.append((k, fac, int(cost), int(hp), dmg / max(0.01, cd)))
W, H = 960, 560
im = Image.new("RGB", (W, H), (14, 18, 24))
dr = ImageDraw.Draw(im)
dr.text((20, 14), "STAGE 3 BALANCE DASHBOARD: 3 FACTIONS UNIT DPS & HP (POST-TUNING)", fill=(235, 242, 250))
cols = {0: (52, 210, 255), 1: (255, 174, 56), 2: (255, 42, 112)}
names = {0: "SYNDICATE", 1: "ORDER", 2: "RKN (F7)"}
for fi in (0, 1, 2):
    dr.rectangle([20 + fi * 145, 38, 34 + fi * 145, 50], fill=cols[fi])
    dr.text((40 + fi * 145, 38), names[fi], fill=(210, 222, 232))
y = 68
for k, fac, cost, hp, dps in units:
    c = cols[fac]
    dr.text((20, y + 2), f"{k:13s} ({cost:3d}cr)", fill=(220, 230, 238))
    bw_dps = int(min(300, dps * 4.4))
    bw_hp = int(min(320, hp * 0.22))
    dr.rectangle([185, y + 2, 185 + bw_dps, y + 13], fill=c)
    dr.text((192 + bw_dps, y + 1), f"{dps:.1f} DPS", fill=c)
    dr.rectangle([575, y + 2, 575 + bw_hp, y + 13], fill=(80, 190, 130))
    dr.text((582 + bw_hp, y + 1), f"{hp} HP", fill=(150, 235, 185))
    y += 24
im.save(OUT)
print("CHART_OK")
