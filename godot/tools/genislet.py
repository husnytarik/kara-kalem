"""Haritayı yatayda genişletir: batıya ve doğuya 3'er yeni mahalle ekler (6 yeni mahalle, toplam 12).
Mevcut şehre dokunmaz: eski yükseklik/renk PNG'si büyük tuvale yapıştırılır, yalnızca yeni bölgeler üretilir.
Bir kez çalıştırılır (bolgeler.json'da 'goldcoast' varsa durur).  Kullanım:  python tools/genislet.py
"""
import json, math, random, re
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

KOK = Path(__file__).resolve().parent.parent
TSCN = KOK / "scenes/city/harita.tscn"
RENK = KOK / "assets/environment/terrain/renk.png"
YUK = KOK / "assets/environment/terrain/yukseklik.png"
SOKAK = KOK / "data/sokak_ag.json"
YOLAG = KOK / "data/yol_ag.json"
BOLJ = KOK / "data/bolgeler.json"
bol_eski = json.loads(BOLJ.read_text(encoding="utf-8"))
if "goldcoast" in bol_eski:
    raise SystemExit("Zaten genisletilmis.")

K = 2.0
S = 2
EX0, EZ0, EW, EH = -364.0, -516.0, 1456, 2376           # eski tuval
X0, Z0, GEN, DER = -668.0, -516.0, 1336.0, 1188.0        # yeni tuval
W, H = int(GEN * S), int(DER * S)
OFS = int((EX0 - X0) * S)                                 # eski tuvalin yeni tuvaldeki piksel kaydırması
MIN_H, MAX_H = -4.0, 18.0
rng = random.Random(1926)
nrng = np.random.default_rng(1926)
KALDIRIM = 2.2
ZEMIN = 2.0
SU_DIP = -3.0

# yeni mahalleler (metre): ad, x0, x1, z0, z1
YENI = {
    "goldcoast": ("Gold Coast", -608, -304, -456, -152),
    "littleitaly": ("Little Italy", -608, -304, -152, 152),
    "stockyards": ("Stockyards", -608, -304, 152, 532),
    "chinatown": ("Chinatown", 304, 608, -456, -152),
    "pilsen": ("Pilsen", 304, 608, -152, 152),
    "bridgeport": ("Bridgeport", 364, 608, 152, 532),
}
BOL = {k: {"ad": v[0], "x0": float(v[1]), "x1": float(v[2]), "z0": float(v[3]), "z1": float(v[4])} for k, v in YENI.items()}

I, J = np.meshgrid(np.arange(W), np.arange(H))
XX = X0 + (I + 0.5) / S
ZZ = Z0 + (J + 0.5) / S


def gurultu(olcek_m, genlik=1.0):
    a = ndi.gaussian_filter(nrng.normal(size=(H, W)), olcek_m * S)
    return a / (a.std() + 1e-9) * genlik


def inreg(x, z, pay=0.0):
    for k, b in BOL.items():
        if b["x0"] + pay <= x <= b["x1"] - pay and b["z0"] + pay <= z <= b["z1"] - pay:
            return k
    return ""


def kiyi(x):
    u = x / K
    return K * (238 + 7 * np.sin(u / 37.0) + 4 * np.sin(u / 13.0 + 1) + 5 * np.sin(u / 71.0 + 2))


def nehir_x(z):
    u = z / K
    return K * (2 + 6 * np.sin(u / 55.0) + 3 * np.sin(u / 23.0 + 1))


def nehir_yari(z):
    return 10 + 3 * np.sin(z / 82.0 + 2)


GOL = ZZ > kiyi(XX)
NEHIR = np.abs(XX - nehir_x(ZZ)) < nehir_yari(ZZ)
SU = GOL | NEHIR
d_su = ndi.distance_transform_edt(~SU) / S

# ---------------- yükseklik ----------------
taban = ZEMIN + gurultu(14, 0.12) + gurultu(40, 0.12)
taban += 9.0 * np.exp(-(((XX + 470) ** 2 + (ZZ + 330) ** 2) / (2 * 70.0 ** 2)))    # Gold Coast kabarıklığı
sd = d_su - ndi.distance_transform_edt(SU) / S
t = np.clip((sd + 2.0) / 6.0, 0, 1)
t = t * t * (3 - 2 * t)
HM = SU_DIP + (taban - SU_DIP) * t
pix = np.clip(np.round((HM - MIN_H) / (MAX_H - MIN_H) * 255), 0, 255).astype(np.uint8)
# eskiyi yapıştır: |x|<=304 her yer; doğuda havaalanı payı (304..364) z>=152
eski_y = np.array(Image.open(YUK))
assert eski_y.shape == (EH, EW), eski_y.shape


def yapistir(yeni, eski):
    """eski görüntüyü (EH,EW[,3]) yeni tuvale uygun bölgelerde yapıştırır."""
    # sütun aralıkları (yeni piksel): x in [-304,304] ve doğu havaalanı payı
    a0, a1 = int((-304 - X0) * S), int((304 - X0) * S)
    yeni[:, a0:a1] = eski[:, a0 - OFS:a1 - OFS]
    b1 = int((364 - X0) * S)
    z0 = int((152 - Z0) * S)
    yeni[z0:, a1:b1] = eski[z0:, a1 - OFS:b1 - OFS]


yapistir(pix, eski_y)
Image.fromarray(pix, "L").save(YUK)
HQ = pix.astype(np.float32) / 255 * (MAX_H - MIN_H) + MIN_H


def yuk(x, z):
    i = min(max(int((x - X0) * S), 0), W - 1)
    j = min(max(int((z - Z0) * S), 0), H - 1)
    return float(HQ[j, i])


# ---------------- yollar ----------------
yollar = []


def yeniden_ornekle(p, adim=2.0):
    p = np.asarray(p, float)
    seg = np.hypot(*np.diff(p, axis=0).T)
    s = np.concatenate([[0], np.cumsum(seg)])
    n = max(2, int(s[-1] / adim) + 1)
    u = np.linspace(0, s[-1], n)
    return np.stack([np.interp(u, s, p[:, 0]), np.interp(u, s, p[:, 1])], axis=1)


def yol_ekle(pts, w, sinif, sari=False, gec=False, kes_su=True):
    pts = yeniden_ornekle(pts)
    ok = np.array([inreg(x, z) != "" for x, z in pts])
    if kes_su and not gec:
        ok &= np.array([d_su[min(max(int((z - Z0) * S), 0), H - 1), min(max(int((x - X0) * S), 0), W - 1)] >= 7.0 for x, z in pts])
    i = 0
    n = len(pts)
    while i < n:
        if not ok[i]:
            i += 1
            continue
        k = i
        while k < n and ok[k]:
            k += 1
        if k - i >= 8:
            yollar.append({"pts": pts[i:k], "w": w, "sinif": sinif, "sari": sari, "gec": gec})
        i = k


XM = 608.0
for z, w in [(-304, 8), (-228, 8), (-152, 10), (-76, 12), (0, 14), (76, 12), (152, 10), (228, 8), (304, 10), (380, 8), (456, 8)]:
    yol_ekle([(-XM, z), (XM, z)], w, "ana", sari=(w >= 12), gec=True)
for x, w in [(-532, 9), (-456, 11), (-380, 11), (380, 11), (456, 11), (532, 9)]:
    yol_ekle([(x, -456), (x, 532)], w, "ana", sari=(w >= 11))
yol_ekle([(-XM, 236), (XM, 236)], 6, "ray", gec=True)
for dg, w, sari in [([(-320, -430), (-420, -300), (-520, -150), (-590, 20)], 9, False),
                    ([(-330, 100), (-440, 230), (-560, 380)], 9, False),
                    ([(330, -430), (430, -300), (540, -150), (600, 10)], 10, True),
                    ([(390, 190), (480, 330), (580, 450)], 9, False)]:
    yol_ekle(dg, w, "ana", sari=sari)


def izgara(reg, aci, sa, sb, w, warp=0.0, lam=70.0, birak=0.12):
    b = BOL[reg]
    cx, cz = (b["x0"] + b["x1"]) / 2, (b["z0"] + b["z1"]) / 2
    R = max(b["x1"] - b["x0"], b["z1"] - b["z0"])
    a = math.radians(aci)
    d1 = (math.cos(a), math.sin(a))
    n1 = (-math.sin(a), math.cos(a))
    ph = rng.uniform(0, 6)
    for eksen in (0, 1):
        sp = sa if eksen == 0 else sb
        d, n = (d1, n1) if eksen == 0 else (n1, d1)
        for k in range(-int(R / sp) - 1, int(R / sp) + 2):
            if rng.random() < birak:
                continue
            off = (k + 0.5) * sp + rng.uniform(-3, 3)
            t0, t1 = -R, R
            if rng.random() < 0.25:
                if rng.random() < 0.5:
                    t0 = rng.uniform(-R * 0.6, 0)
                else:
                    t1 = rng.uniform(0, R * 0.6)
            pts = []
            for t_ in np.arange(t0, t1, 2.0):
                x = cx + n[0] * off + d[0] * t_
                z = cz + n[1] * off + d[1] * t_
                if warp:
                    x += warp * math.sin(z / lam + ph)
                    z += warp * math.cos(x / lam + ph)
                if b["x0"] <= x <= b["x1"] and b["z0"] <= z <= b["z1"]:
                    pts.append((x, z))
            if len(pts) > 8:
                yol_ekle(pts, w, "yan")


izgara("goldcoast", -15, 52, 46, 6, 6.0, 60, 0.45)
izgara("littleitaly", 6, 36, 34, 6, 1.5, 90, 0.45)
izgara("stockyards", 0, 56, 44, 7, 1.5, 100, 0.4)
izgara("chinatown", -8, 32, 30, 5, 1.0, 80, 0.4)
izgara("pilsen", 12, 40, 36, 6, 2.5, 90, 0.5)
izgara("bridgeport", 0, 50, 42, 6, 2.0, 100, 0.45)

# ---------------- yol maskeleri ----------------
M_KALDIR = Image.new("L", (W, H), 0)
M_ASFALT = Image.new("L", (W, H), 0)
M_RAY = Image.new("L", (W, H), 0)
dk, da, dr = ImageDraw.Draw(M_KALDIR), ImageDraw.Draw(M_ASFALT), ImageDraw.Draw(M_RAY)


def px(p):
    return [((x - X0) * S, (z - Z0) * S) for x, z in p]


def cizgi(draw, pts, genislik_m):
    pp = px(pts)
    gw = max(1, int(round(genislik_m * S)))
    draw.line(pp, fill=255, width=gw, joint="curve")
    r = gw / 2
    for (x, y) in (pp[0], pp[-1]):
        draw.ellipse([x - r, y - r, x + r, y + r], fill=255)


for y in yollar:
    if y["sinif"] == "ray":
        cizgi(dr, y["pts"], y["w"])
    else:
        cizgi(dk, y["pts"], y["w"] + 2 * KALDIRIM)
for y in yollar:
    if y["sinif"] != "ray":
        cizgi(da, y["pts"], y["w"])
KALDIR = np.array(M_KALDIR) > 0
ASFALT = np.array(M_ASFALT) > 0
RAY = np.array(M_RAY) > 0

# ---------------- iskeleler (göl kıyısı) ----------------
guverte = []
for xp in list(range(-590, -310, 54)) + list(range(380, 600, 54)):
    zk = float(kiyi(xp))
    z_a, z_b = zk - 8, min(zk + 24, 532 - 3)
    guverte.append({"x": xp, "z": (z_a + z_b) / 2, "y": ZEMIN, "w": 7.0, "d": z_b - z_a, "renk": [0.36, 0.27, 0.18]})
PIER = np.zeros((H, W), bool)
for g in guverte:
    PIER[int((g["z"] - g["d"] / 2 - Z0) * S):int((g["z"] + g["d"] / 2 - Z0) * S) + 1,
         int((g["x"] - g["w"] / 2 - X0) * S):int((g["x"] + g["w"] / 2 - X0) * S) + 1] = True

# ---------------- parseller ----------------
OCC = ndi.binary_dilation(KALDIR | RAY, iterations=1)
OCC |= d_su < 5.5
OCC |= ndi.binary_dilation(PIER, iterations=3)
disarisi = np.ones((H, W), bool)
for k, b in BOL.items():
    disarisi[(XX >= b["x0"] + 2.5) & (XX <= b["x1"] - 2.5) & (ZZ >= b["z0"] + 2.5) & (ZZ <= b["z1"] - 2.5)] = False
OCC |= disarisi
LOTMASK = np.zeros((H, W), bool)

TUGLA = [(0.55, 0.30, 0.25), (0.59, 0.36, 0.31), (0.50, 0.27, 0.22), (0.62, 0.40, 0.30), (0.66, 0.55, 0.38), (0.55, 0.52, 0.48), (0.48, 0.30, 0.26), (0.60, 0.34, 0.22)]
TAS = [(0.70, 0.67, 0.60), (0.58, 0.58, 0.60), (0.66, 0.60, 0.50), (0.50, 0.50, 0.52), (0.72, 0.70, 0.64)]
DEPO = [(0.45, 0.30, 0.24), (0.40, 0.33, 0.28), (0.36, 0.38, 0.40), (0.50, 0.36, 0.26), (0.42, 0.26, 0.20)]
VILLA = [(0.82, 0.78, 0.66), (0.78, 0.74, 0.70), (0.70, 0.78, 0.68), (0.85, 0.82, 0.74), (0.66, 0.56, 0.44)]
FABRIKA = [(0.38, 0.27, 0.22), (0.33, 0.28, 0.26), (0.43, 0.30, 0.22), (0.30, 0.26, 0.25)]
CIN = [(0.60, 0.28, 0.22), (0.52, 0.34, 0.24), (0.66, 0.46, 0.26), (0.45, 0.30, 0.28), (0.58, 0.22, 0.20)]

TIP = {
    "goldcoast": dict(w=(12, 19), d=(11, 15), kat=[2, 3, 3, 4], kh=3.5, set=(1.0, 3.0), pal=VILLA, ana=1),
    "littleitaly": dict(w=(9, 15), d=(10, 14), kat=[3, 3, 4, 4], kh=3.6, set=(0.2, 0.8), pal=TUGLA, ana=1),
    "stockyards": dict(w=(13, 30), d=(10, 16), kat=[1, 2, 2, 3], kh=5.2, set=(0.4, 1.5), pal=DEPO, ana=0),
    "chinatown": dict(w=(7, 12), d=(8, 12), kat=[3, 4, 4, 5], kh=3.4, set=(0.1, 0.5), pal=CIN, ana=1),
    "pilsen": dict(w=(9, 16), d=(9, 13), kat=[3, 3, 4, 5], kh=3.5, set=(0.2, 0.8), pal=TUGLA, ana=1),
    "bridgeport": dict(w=(10, 17), d=(10, 15), kat=[2, 3, 4], kh=3.5, set=(0.3, 1.2), pal=TUGLA, ana=0),
}
FAB = ("stockyards", "bridgeport")


def kutu_noktalari(cx, cz, th, w, d, pay, adim=0.4):
    c, s = math.cos(th), math.sin(th)
    U, V = np.meshgrid(np.arange(-w / 2 - pay, w / 2 + pay + 0.01, adim), np.arange(-d / 2 - pay, d / 2 + pay + 0.01, adim))
    X = cx + U * c + V * s
    Z = cz - U * s + V * c
    return ((Z - Z0) * S).astype(int), ((X - X0) * S).astype(int)


lotlar = []


def lot_dene(cx, cz, th, w, d, reg):
    c, s = math.cos(th), math.sin(th)
    for sx in (-1, 1):
        for sz in (-1, 1):
            x = cx + sx * w / 2 * c + sz * d / 2 * s
            z = cz - sx * w / 2 * s + sz * d / 2 * c
            if inreg(x, z, 2.5) != reg:
                return False
    j, i = kutu_noktalari(cx, cz, th, w, d, 0.3)
    if j.min() < 0 or i.min() < 0 or j.max() >= H or i.max() >= W:
        return False
    if OCC[j, i].any():
        return False
    j2, i2 = kutu_noktalari(cx, cz, th, w, d, 0.2)
    OCC[np.clip(j2, 0, H - 1), np.clip(i2, 0, W - 1)] = True
    j3, i3 = kutu_noktalari(cx, cz, th, w, d, 0.0, 0.3)
    LOTMASK[np.clip(j3, 0, H - 1), np.clip(i3, 0, W - 1)] = True
    return True


def lotla(y, sira_no=0):
    p = y["pts"]
    seg = np.hypot(*np.diff(p, axis=0).T)
    sc = np.concatenate([[0], np.cumsum(seg)])
    L = sc[-1]

    def at(s):
        return np.array([np.interp(s, sc, p[:, 0]), np.interp(s, sc, p[:, 1])])

    for yan in (-1, 1):
        s = 1.0
        while s < L - 4:
            ilk = at(min(s + 6, L))
            ilk2 = at(min(s + 7, L))
            tt = (ilk2 - ilk) / (np.hypot(*(ilk2 - ilk)) + 1e-9)
            reg0 = inreg(*(ilk + np.array([-tt[1], tt[0]]) * yan * (y["w"] / 2 + 12)))
            tp = TIP.get(reg0)
            if tp is None:
                s += 4
                continue
            wl = rng.uniform(*tp["w"])
            d = rng.uniform(*tp["d"])
            fab = False
            if reg0 in FAB and rng.random() < 0.45:
                wl, d, fab = rng.uniform(24, 38), rng.uniform(14, 20), True
            if s + wl > L:
                break
            a, b = at(s), at(s + wl)
            m = (a + b) / 2
            T = (b - a) / (np.hypot(*(b - a)) + 1e-9)
            N = np.array([-T[1], T[0]]) * yan
            sb_ = rng.uniform(*tp["set"])
            off = y["w"] / 2 + KALDIRIM + 1.1 + sb_ + d / 2 + sira_no * 13.5
            cx, cz = m[0] + N[0] * off, m[1] + N[1] * off
            th = math.atan2(-T[1], T[0])
            reg = inreg(cx, cz)
            if reg == reg0 and lot_dene(cx, cz, th, wl - 0.5, d, reg):
                kat = rng.choice(tp["kat"])
                if y["sinif"] == "ana":
                    kat += tp["ana"]
                kh, pal = tp["kh"], tp["pal"]
                if fab:
                    kat, kh, pal = rng.choice([2, 2, 3]), 5.2, FABRIKA
                lotlar.append({"cx": cx, "cz": cz, "th": th, "w": wl - 0.5, "d": d, "reg": reg, "kat": kat, "kh": kh,
                               "renk": rng.choice(pal), "ana": y["sinif"] == "ana"})
                s += wl + rng.uniform(0.2, 1.5)
            else:
                s += 3.5


for sira_no in (0, 1, 2):
    for y in sorted((y for y in yollar if y["sinif"] != "ray"), key=lambda q: (q["sinif"] != "ana", -q["w"])):
        lotla(y, sira_no)

from scipy.spatial import cKDTree
ornek, teget, ygen, yid = [], [], [], []
for ki, y in enumerate(yollar):
    if y["sinif"] == "ray":
        continue
    p = y["pts"]
    t_ = np.gradient(p, axis=0)
    t_ /= (np.hypot(t_[:, 0], t_[:, 1])[:, None] + 1e-9)
    yid.append(np.full(len(p), ki))
    ornek.append(p)
    teget.append(t_)
    ygen.append(np.full(len(p), y["w"]))
ornek, teget, ygen, yid = np.concatenate(ornek), np.concatenate(teget), np.concatenate(ygen), np.concatenate(yid)
agac_ = cKDTree(ornek)
for gecis in range(2):
    adaylar = []
    for gx in np.arange(X0 + 4, X0 + GEN - 4, 2.0):
        for gz in np.arange(Z0 + 4, Z0 + DER - 4, 2.0):
            r = inreg(gx, gz, 3)
            if not r:
                continue
            if OCC[int((gz - Z0) * S), int((gx - X0) * S)]:
                continue
            dist, k = agac_.query([gx, gz])
            if dist > ygen[k] / 2 + KALDIRIM + 45:
                continue
            adaylar.append((dist + rng.uniform(0, 9), gx, gz, k))
    adaylar.sort()
    for _, gx, gz, k in adaylar:
        if OCC[int((gz - Z0) * S), int((gx - X0) * S)]:
            continue
        reg = inreg(gx, gz)
        tp = TIP[reg]
        wl0, d0, fab = rng.uniform(*tp["w"]), rng.uniform(*tp["d"]), False
        if reg in FAB and rng.random() < 0.4:
            wl0, d0, fab = rng.uniform(24, 38), rng.uniform(14, 20), True
        T = teget[k]
        th0 = math.atan2(-T[1], T[0])
        for sc_, dth in ((1.0, 0.0), (0.8, 0.0), (0.65, 0.0), (0.8, 0.35), (0.65, -0.35), (0.55, 0.0)):
            th = th0 + dth
            wl, d = wl0 * sc_, d0 * sc_
            if wl < 7 or d < 7:
                continue
            if lot_dene(gx, gz, th, wl, d, reg):
                kat = rng.choice(tp["kat"])
                kh, pal = tp["kh"], tp["pal"]
                if fab:
                    kat, kh, pal = rng.choice([2, 2, 3]), 5.2, FABRIKA
                lotlar.append({"cx": gx, "cz": gz, "th": th, "w": wl, "d": d, "reg": reg, "kat": kat, "kh": kh,
                               "renk": rng.choice(pal), "ana": False})
                break

# ---------------- adlı işletmeler ----------------
# (ad, ozel). Özel = karargâh/özel yer (işletme sayılmaz). İsim türü oyun.gd KURAL'ından çıkar.
ISIM = {
    "goldcoast": [("North Side Garage", True), ("Gold Coast Bank", False), ("Lakeshore Club", False), ("Ritz Hotel", False), ("Whitmore Mansion", False),
                  ("Perfumery Lenoir", False), ("Gallery Vasari", False), ("Chauffeur Service", False), ("Jeweler Haskell", False), ("Society Library", False),
                  ("Attorney Hale & Sons", False), ("Tea Room", False), ("Cinema Orpheum", False), ("Florist", False), ("Gold Coast Diner", False), ("Boarding House Wren", False)],
    "littleitaly": [("Genna Olive Oil Co.", True), ("Genna Social Hall", False), ("St. Mary Church", False), ("Pool Hall Salerno", False), ("Little Italy Bar", False),
                    ("Bakery Rossi", False), ("Tenement Via Roma", False), ("Tenement Via Napoli", False), ("Tailor Bellini", False), ("Cannery Amato", False),
                    ("Soda Fountain Vesuvio", False), ("Cobbler Santoro", False), ("Boarding House Esposito", False), ("Grocer Lombardi", False), ("Laundry Mulberry", False), ("Smith Giordano", False)],
    "stockyards": [("Union Stockyard Gate", True), ("Meatpacking Plant", False), ("Cold Storage Armour", False), ("Cattle Pens Office", False), ("Rail Depot West", False),
                   ("Warehouse Swift", False), ("Tool & Die Hartung", False), ("Brick Works", False), ("Sweatshop Kowalski", False), ("Foundry Jarvis", False),
                   ("Stockyards Bar", False), ("Boarding House Yards", False), ("Tenement Packingtown", False), ("Soup Kitchen Hall", False), ("Coal Yard Bauer", False), ("Junk Dealer Moe", False)],
    "chinatown": [("Hip Sing Tong", True), ("Tong Social Club", False), ("Laundry Wong", False), ("Tea House Lotus", False), ("Herbalist Chen", False),
                  ("Restaurant Jade Garden", False), ("Pool Hall Dragon", False), ("Tenement Pagoda", False), ("Tailor Lee", False), ("Grocer Fong", False),
                  ("Bath House Moon", False), ("Printer Lim", False), ("Boarding House Canton", False), ("Smith Hong", False), ("Opium Den Lantern Bar", False), ("Soda Fountain Orient", False)],
    "pilsen": [("Pilsen Brewery", False), ("Bohemian Social Hall", False), ("St. Procopius Church", False), ("Pool Hall Novak", False), ("Tavern Prague Bar", False),
               ("Tenement Pilsen I", False), ("Tenement Pilsen II", False), ("Bakery Dvorak", False), ("Tailor Kral", False), ("Carpenter Svoboda", False),
               ("Boarding House Czech", False), ("Soda Fountain Hus", False), ("Grocer Horak", False), ("Laundry Sokol", False), ("Foundry Pilsen", False), ("Print Shop Cesky", False)],
    "bridgeport": [("Bridgeport Hall", True), ("Warehouse Canal", False), ("Rail Depot East", False), ("Grain Elevator", False), ("Coal Yard Riley", False),
                   ("Ship Chandler Eastern", False), ("Cannery Bridgeport", False), ("Pool Hall Daley", False), ("Bar Bridgeport Tap", False), ("Tenement Canalside", False),
                   ("Tenement Halsted", False), ("Boarding House Bridge", False), ("Smith Foley", False), ("Tool & Die Canal", False), ("Soda Fountain Canal", False), ("Church St. Barbara", False)],
}
atama = {}
for reg in BOL:
    L = [l for l in lotlar if l["reg"] == reg]
    ms = BOL[reg]
    mx, mz = (ms["x0"] + ms["x1"]) / 2, (ms["z0"] + ms["z1"]) / 2
    ozel = [b for b in ISIM[reg] if b[1]]
    norm = [b for b in ISIM[reg] if not b[1]]
    L.sort(key=lambda l: (l["cx"] - mx) ** 2 + (l["cz"] - mz) ** 2)
    print("%-12s lot %3d  işletme %2d" % (reg, len(L), len(ISIM[reg])))
    for b in ozel:
        atama[id(L.pop(0))] = b
    rng.shuffle(L)
    for b in norm:
        if L:
            atama[id(L.pop())] = b

# ---------------- tscn: yeni binaları ekle ----------------
yeni = []
sayac = 5000
adsay = 0


def temiz_ad(s):
    return re.sub(r"[^A-Za-z0-9_]", "", s.replace(" ", "_").replace("'", ""))


for l in lotlar:
    c, s = math.cos(l["th"]), math.sin(l["th"])
    zem = [yuk(l["cx"] + sx * l["w"] / 2 * c + sz * l["d"] / 2 * s, l["cz"] - sx * l["w"] / 2 * s + sz * l["d"] / 2 * c)
           for sx in (-1, 0, 1) for sz in (-1, 0, 1)]
    taban_y = min(zem) - 0.25
    h = l["kat"] * l["kh"] + 1.0 + (max(zem) - taban_y)
    r, g, b = l["renk"]
    b_ = atama.get(id(l))
    if b_:
        adsay += 1
        ad, ozel, dol = b_[0], b_[1], False
        isim = "%s_%s" % (temiz_ad(ad), l["reg"][:3])
    else:
        sayac += 1
        ad, ozel, dol = "", False, True
        isim = "Dolgu_%d" % sayac
    t = [round(v, 5) for v in (c, 0, s, 0, 1, 0, -s, 0, c)] + [round(l["cx"], 2), round(taban_y, 3), round(l["cz"], 2)]
    blok = '[node name="%s" parent="Binalar" instance=ExtResource("3_vwpxd")]\n' % isim
    blok += "transform = Transform3D(%s)\n" % ", ".join(str(v) for v in t)
    blok += 'ad = "%s"\nbolge = "%s"\n' % (ad, l["reg"])
    if ozel:
        blok += "ozel = true\n"
    if dol:
        blok += "dolgu = true\n"
    blok += "boyut = Vector3(%.2f, %.2f, %.2f)\nrenk = Color(%.3f, %.3f, %.3f, 1)\n" % (l["w"], h, l["d"], r, g, b)
    yeni.append(blok.rstrip("\n"))
s_ = TSCN.read_text(encoding="utf-8")
editable = re.findall(r"^\[editable [^\n]*\]\s*$", s_, flags=re.M)
s_ = re.sub(r"^\[editable [^\n]*\]\s*$", "", s_, flags=re.M).rstrip("\n")
TSCN.write_text(s_ + "\n\n" + "\n".join(yeni) + "\n\n" + "\n".join(editable) + "\n", encoding="utf-8")
print("yeni parsel:", len(lotlar), "adlı:", adsay, "dolgu:", sayac - 5000)

# ---------------- doku ----------------
tex = np.zeros((H, W, 3), np.float32)
ci = gurultu(3, 1.0)
tex[:] = np.array([74, 104, 62], np.float32) + ci[..., None] * np.array([6, 7, 5])
ZEMIN_R = np.array([112, 104, 92], np.float32) + gurultu(1.2, 1.0)[..., None] * 4
birlesim = np.zeros((H, W), bool)
for k, b in BOL.items():
    birlesim[(XX >= b["x0"]) & (XX <= b["x1"]) & (ZZ >= b["z0"]) & (ZZ <= b["z1"])] = True
tex[birlesim] = ZEMIN_R[birlesim]
bos = birlesim & ~OCC & ~KALDIR & ~RAY & ~LOTMASK & ~SU
dist = ndi.distance_transform_edt(bos) / S
park = ndi.binary_dilation(dist >= 4.5, iterations=int(4.5 * S)) & bos
lab, n = ndi.label(park)
alan = ndi.sum(park, lab, range(1, n + 1)) / (S * S)
park = np.isin(lab, [k + 1 for k in range(n) if alan[k] > 160])
tex[park] = (np.array([66, 116, 56], np.float32) + ci[..., None] * np.array([6, 9, 5]))[park]
kum = (d_su < 3.2) & ~SU
tex[kum] = np.array([188, 172, 128], np.float32) + ci[kum][:, None] * 5
tex[SU] = np.array([34, 74, 96], np.float32) + ci[SU][:, None] * 3
tex[KALDIR] = (150, 147, 140)
tex[ASFALT] = np.array([58, 58, 62], np.float32) + gurultu(0.8, 1.0)[ASFALT][:, None] * 2.5
tex[RAY] = (88, 84, 78)
im = Image.fromarray(np.clip(tex, 0, 255).astype(np.uint8), "RGB")
d = ImageDraw.Draw(im)
SARI = (214, 178, 60)
for y in yollar:
    if y["sinif"] == "ray":
        p = y["pts"]
        z = float(p[0][1])
        for x in np.arange(p[0][0], p[-1][0], 0.9):
            d.line(px([(x, z - 2.4), (x, z + 2.4)]), fill=(58, 44, 34), width=1)
        for dz in (-0.7, 0.7):
            d.line(px([(p[0][0], z + dz), (p[-1][0], z + dz)]), fill=(150, 150, 154), width=1)
for k, y in enumerate(yollar):
    if not y["sari"]:
        continue
    p = y["pts"]
    seg = np.hypot(*np.diff(p, axis=0).T)
    sc = np.concatenate([[0], np.cumsum(seg)])
    for s0 in np.arange(2, sc[-1] - 3, 5.0):
        a = np.array([np.interp(s0, sc, p[:, 0]), np.interp(s0, sc, p[:, 1])])
        b = np.array([np.interp(s0 + 2.5, sc, p[:, 0]), np.interp(s0 + 2.5, sc, p[:, 1])])
        m = (a + b) / 2
        if any(yid[h] != k and np.hypot(*(ornek[h] - m)) < ygen[h] / 2 + 1.5 for h in agac_.query_ball_point(m, 12.0)):
            continue
        if any(abs(m[1] - o["pts"][0][1]) < o["w"] / 2 + 0.5 and o["sinif"] == "ray" for o in yollar):
            continue
        d.line(px([a, b]), fill=SARI, width=max(1, int(0.3 * S)))
arr = np.array(im)
eski_r = np.array(Image.open(RENK).convert("RGB"))
assert eski_r.shape[:2] == (EH, EW)
yapistir(arr, eski_r)
Image.fromarray(arr, "RGB").save(RENK)

# ---------------- lamba, ağaç ----------------
lamba, agac = [], []


def yolda(x, z):
    j, i = int((z - Z0) * S), int((x - X0) * S)
    return not (0 <= j < H and 0 <= i < W) or ASFALT[j, i] or RAY[j, i] or SU[j, i] or LOTMASK[j, i] or OCC[j, i] and not KALDIR[j, i]


for y in yollar:
    if y["sinif"] == "ray":
        continue
    p = y["pts"]
    seg = np.hypot(*np.diff(p, axis=0).T)
    sc = np.concatenate([[0], np.cumsum(seg)])
    adim_l = 26.0 if y["sinif"] == "ana" else 44.0
    adim_a = 30.0 if y["sinif"] == "ana" else 26.0
    for kind, adim, lst in (("l", adim_l, lamba), ("a", adim_a, agac)):
        s0 = rng.uniform(4, 12)
        sira_ = 0
        while s0 < sc[-1] - 4:
            a = np.array([np.interp(s0, sc, p[:, 0]), np.interp(s0, sc, p[:, 1])])
            b = np.array([np.interp(s0 + 1.5, sc, p[:, 0]), np.interp(s0 + 1.5, sc, p[:, 1])])
            T = (b - a) / (np.hypot(*(b - a)) + 1e-9)
            N = np.array([-T[1], T[0]])
            for yan in (-1, 1):
                if (sira_ + (yan > 0)) % 2:
                    continue
                q = a + N * yan * (y["w"] / 2 + (0.7 if kind == "l" else 1.3))
                if not yolda(q[0], q[1]) and inreg(q[0], q[1]):
                    lst.append([round(float(q[0]), 1), round(float(q[1]), 1)])
            sira_ += 1
            s0 += adim
pj, pi = np.where(park)
if len(pj):
    for _ in range(int(park.sum() / (S * S) / 55)):
        k = rng.randrange(len(pj))
        agac.append([round(float(X0 + pi[k] / S), 1), round(float(Z0 + pj[k] / S), 1)])
sk = json.loads(SOKAK.read_text(encoding="utf-8"))
sk["lamba"] += lamba
sk["agac"] += agac
sk["iskele"] += guverte
SOKAK.write_text(json.dumps(sk), encoding="utf-8")
ya = json.loads(YOLAG.read_text(encoding="utf-8"))
ya += [{"pts": [[round(float(x), 1), round(float(z), 1)] for x, z in y["pts"]], "w": y["w"], "sinif": y["sinif"]}
       for y in yollar if y["sinif"] != "ray"]
YOLAG.write_text(json.dumps(ya), encoding="utf-8")
print("yol:", len(yollar), "lamba:", len(lamba), "agac:", len(agac), "iskele:", len(guverte))

# ---------------- bolgeler.json ----------------
for k, b in BOL.items():
    bol_eski[k] = {"ad": b["ad"], "x0": b["x0"], "x1": b["x1"], "z0": b["z0"], "z1": b["z1"],
                   "poly": [[b["x0"], b["z0"]], [b["x1"], b["z0"]], [b["x1"], b["z1"]], [b["x0"], b["z1"]]]}
BOLJ.write_text(json.dumps(bol_eski, indent=1, ensure_ascii=False), encoding="utf-8")
print("bitti")
