"""Haritayı kuzeye genişletir: 12 yeni mahalle (3 sıra x 4 sütun), şehir alanı 2 katına çıkar.
Mevcut şehre dokunmaz: eski yükseklik/renk PNG'si büyük tuvalin güney yarısına yapıştırılır; yalnızca
z < -456 bandı üretilir. Nehir aynı eğriyle kuzeye uzar, ana caddeler köprüyle geçer.
Bir kez çalıştırılır (bolgeler.json'da 'uptown' varsa durur).
Kullanım (godot/ klasöründen):  python tools/genislet_kuzey.py  ardından  python tools/yol_grafi_uret.py
"""
import json, math, random, re
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from scipy.spatial import cKDTree

KOK = Path(__file__).resolve().parent.parent
TSCN = KOK / "scenes/city/harita.tscn"
RENK = KOK / "assets/environment/terrain/renk.png"
YUK = KOK / "assets/environment/terrain/yukseklik.png"
SOKAK = KOK / "data/sokak_ag.json"
YOLAG = KOK / "data/yol_ag.json"
BOLJ = KOK / "data/bolgeler.json"
AYAR = KOK / "data/yol_mahalle.json"
bol_eski = json.loads(BOLJ.read_text(encoding="utf-8"))
if "uptown" in bol_eski:
    raise SystemExit("Zaten kuzeye genisletilmis.")

K = 2.0
S = 2
X0, GEN = -668.0, 1336.0
EZ0, EDER = -516.0, 1188.0                 # eski tuval
Z0, DER = -1704.0, 2376.0                  # yeni tuval
W, H = int(GEN * S), int(DER * S)
OFS = int((EZ0 - Z0) * S)                  # eski tuvalin satır kaydırması (2376)
SINIR = -456.0                             # eski mahallelerin kuzey kenarı
ZN1 = -440.0                               # üretim alanının güney ucu
HN = int((ZN1 - Z0) * S)
MIN_H, MAX_H = -4.0, 18.0
rng = random.Random(1931)
nrng = np.random.default_rng(1931)
KALDIRIM = 2.2
ZEMIN = 2.0
SU_DIP = -3.0

SUT = [(-608, -304), (-304, 0), (0, 304), (304, 608)]
SIRA = [(-852, -456), (-1248, -852), (-1644, -1248)]
YENI = {
    "wicker": ("Wicker Park", 0, 0), "gooseisland": ("Goose Island", 1, 0), "rivernorth": ("River North", 2, 0), "streeterville": ("Streeterville", 3, 0),
    "humboldt": ("Humboldt Park", 0, 1), "bucktown": ("Bucktown", 1, 1), "oldtown": ("Old Town", 2, 1), "lincolnpark": ("Lincoln Park", 3, 1),
    "logansquare": ("Logan Square", 0, 2), "ravenswood": ("Ravenswood", 1, 2), "lakeview": ("Lakeview", 2, 2), "uptown": ("Uptown", 3, 2),
}
BOL = {}
for k, (ad, c, r) in YENI.items():
    BOL[k] = {"ad": ad, "x0": float(SUT[c][0]), "x1": float(SUT[c][1]), "z0": float(SIRA[r][0]), "z1": float(SIRA[r][1])}
PARK = {"humboldt": (-575, -1185, -405, -985), "lincolnpark": (440, -1215, 595, -905)}   # x0, z0, x1, z1

I, J = np.meshgrid(np.arange(W), np.arange(HN))
XX = X0 + (I + 0.5) / S
ZZ = Z0 + (J + 0.5) / S


def gurultu(olcek_m, genlik=1.0):
    a = ndi.gaussian_filter(nrng.normal(size=(HN, W)), olcek_m * S)
    return a / (a.std() + 1e-9) * genlik


def inreg(x, z, pay=0.0):
    for k, b in BOL.items():
        if b["x0"] + pay <= x <= b["x1"] - pay and b["z0"] + pay <= z <= b["z1"] - pay:
            return k
    return ""


def parkta(x, z, pay=0.0):
    for k, (a, b, c, d) in PARK.items():
        if a - pay <= x <= c + pay and b - pay <= z <= d + pay:
            return k
    return ""


def nehir_x(z):
    u = z / K
    return K * (2 + 6 * np.sin(u / 55.0) + 3 * np.sin(u / 23.0 + 1))


def nehir_yari(z):
    return 10 + 3 * np.sin(z / 82.0 + 2)


SU = np.abs(XX - nehir_x(ZZ)) < nehir_yari(ZZ)
d_su = ndi.distance_transform_edt(~SU) / S

# ---------------- yükseklik ----------------
taban = ZEMIN + gurultu(14, 0.12) + gurultu(40, 0.12)
taban += 14.0 * np.exp(-(((XX + 85 * K) ** 2 + (ZZ + 150 * K) ** 2) / (2 * (48.0 * K) ** 2)))   # Hilltop tepesinin kuzey eteği
taban += 5.0 * np.exp(-(((XX + 470) ** 2 + (ZZ + 1450) ** 2) / (2 * 80.0 ** 2)))                # Logan Square sırtı
taban += 3.0 * np.exp(-(((XX - 520) ** 2 + (ZZ + 1060) ** 2) / (2 * 60.0 ** 2)))                # Lincoln Park tepeciği
sd = d_su - ndi.distance_transform_edt(SU) / S
t = np.clip((sd + 2.0) / 6.0, 0, 1)
t = t * t * (3 - 2 * t)
HM = SU_DIP + (taban - SU_DIP) * t
pix_n = np.clip(np.round((HM - MIN_H) / (MAX_H - MIN_H) * 255), 0, 255).astype(np.float32)

eski_y = np.array(Image.open(YUK)).astype(np.float32)
assert eski_y.shape == (int(EDER * S), W), eski_y.shape
pix = np.zeros((H, W), np.float32)
pix[OFS:] = eski_y
jb0, jb1 = int((-500 - Z0) * S), int((SINIR - Z0) * S)     # karışım bandı: z -500..-456
pix[:jb0] = pix_n[:jb0]
for j in range(jb0, jb1):
    w = (j - jb0) / (jb1 - jb0)
    w = w * w * (3 - 2 * w)
    pix[j] = pix_n[j] * (1 - w) + pix[j] * w
pix8 = np.clip(np.round(pix), 0, 255).astype(np.uint8)
Image.fromarray(pix8, "L").save(YUK)
HQ = pix8.astype(np.float32) / 255 * (MAX_H - MIN_H) + MIN_H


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


def dsu(x, z):
    return d_su[min(max(int((z - Z0) * S), 0), HN - 1), min(max(int((x - X0) * S), 0), W - 1)]


def yol_ekle(pts, w, sinif, sari=False, gec=False, kes_su=True):
    pts = yeniden_ornekle(pts)
    ok = np.array([inreg(x, z) != "" for x, z in pts])
    if kes_su and not gec:
        ok &= np.array([dsu(x, z) >= 7.0 for x, z in pts])
    if sinif == "yan":
        ok &= np.array([parkta(x, z, 4.0) == "" for x, z in pts])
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
ZUST = -1644.0
# doğu-batı caddeleri (nehri köprüyle geçer)
for z in range(-480, -1621, -76):
    w = 14 if z in (-632, -1012, -1392) else (10 if z in (-860, -1240, -1544) else 8)
    yol_ekle([(-XM, z), (XM, z)], w, "ana", sari=(w >= 12), gec=True)
# kuzey-güney caddeleri: eski şehrin caddeleriyle aynı hizada, SINIR'da birleşir
for x, w in [(-532, 9), (-456, 11), (-380, 11), (-228, 9), (-152, 11), (-76, 11), (76, 11), (152, 11), (228, 9), (380, 11), (456, 11), (532, 9)]:
    yol_ekle([(x, ZUST), (x, SINIR)], w, "ana", sari=(w >= 11 and x in (-456, 152, 456)))
# tren hattı (Ravenswood-Bucktown arası, nehri demir köprüyle geçer)
yol_ekle([(-XM, -1126), (XM, -1126)], 6, "ray", gec=True)
# çapraz caddeler (Milwaukee, Lincoln, Clark benzeri)
yol_ekle([(-40, -500), (-170, -720), (-330, -930), (-520, -1180), (-600, -1290)], 10, "ana", sari=True)
yol_ekle([(40, -520), (140, -760), (260, -1010), (400, -1300), (560, -1600)], 10, "ana", sari=True)
yol_ekle([(330, -470), (420, -640), (560, -820)], 8, "ana")
yol_ekle([(-560, -1330), (-440, -1500), (-330, -1640)], 8, "ana")


def izgara(reg, aci, sa, sb, w, warp=0.0, lam=70.0, birak=0.0):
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
            off = (k + 0.5) * sp
            pts = []
            for t_ in np.arange(-R, R, 2.0):
                x = cx + n[0] * off + d[0] * t_
                z = cz + n[1] * off + d[1] * t_
                if warp:
                    x += warp * math.sin(z / lam + ph)
                    z += warp * math.cos(x / lam + ph)
                if b["x0"] <= x <= b["x1"] and b["z0"] <= z <= b["z1"]:
                    pts.append((x, z))
            if len(pts) > 8:
                yol_ekle(pts, w, "yan")


izgara("wicker", 0, 40, 38, 6)
izgara("gooseisland", 0, 62, 54, 7, birak=0.2)
izgara("rivernorth", 0, 38, 36, 6)
izgara("streeterville", 0, 38, 38, 7)
izgara("humboldt", 0, 46, 42, 6)
izgara("bucktown", 0, 40, 38, 6)
izgara("oldtown", 0, 36, 34, 6, 2.0, 90)
izgara("lincolnpark", 0, 48, 44, 6, 4.0, 70)
izgara("logansquare", 0, 50, 46, 6, 3.0, 80)
izgara("ravenswood", 0, 48, 42, 6)
izgara("lakeview", 0, 42, 40, 6)
izgara("uptown", 0, 38, 36, 7)

# ---------------- yol maskeleri ----------------
M_KALDIR = Image.new("L", (W, HN), 0)
M_ASFALT = Image.new("L", (W, HN), 0)
M_RAY = Image.new("L", (W, HN), 0)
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

# ---------------- köprüler ----------------
guverte = []
for y in yollar:
    if not y["gec"]:
        continue
    zc = float(y["pts"][0][1])
    satir = SU[int((zc - Z0) * S)]
    xs_ = np.where(satir)[0]
    if len(xs_) == 0:
        continue
    xa, xb = X0 + xs_.min() / S - 5, X0 + (xs_.max() + 1) / S + 5
    ray = y["sinif"] == "ray"
    guverte.append({"x": round((xa + xb) / 2, 2), "z": zc, "y": ZEMIN + 0.05, "w": round(xb - xa, 2), "d": y["w"] + (1.0 if not ray else 0.5),
                    "renk": [0.30, 0.30, 0.32] if not ray else [0.22, 0.2, 0.2]})
PIER = np.zeros((HN, W), bool)
for g in guverte:
    PIER[int((g["z"] - g["d"] / 2 - Z0) * S):int((g["z"] + g["d"] / 2 - Z0) * S) + 1,
         int((g["x"] - g["w"] / 2 - X0) * S):int((g["x"] + g["w"] / 2 - X0) * S) + 1] = True

# ---------------- parseller ----------------
OCC = ndi.binary_dilation(KALDIR | RAY, iterations=1)
OCC |= d_su < 5.5
OCC |= ndi.binary_dilation(PIER, iterations=3)
disarisi = np.ones((HN, W), bool)
for k, b in BOL.items():
    disarisi[(XX >= b["x0"] + 2.5) & (XX <= b["x1"] - 2.5) & (ZZ >= b["z0"] + 2.5) & (ZZ <= b["z1"] - 2.5)] = False
OCC |= disarisi
PARKM = np.zeros((HN, W), bool)
for k, (a, b, c, d) in PARK.items():
    PARKM |= (XX >= a) & (XX <= c) & (ZZ >= b) & (ZZ <= d)
OCC |= PARKM
LOTMASK = np.zeros((HN, W), bool)

TUGLA = [(0.55, 0.30, 0.25), (0.59, 0.36, 0.31), (0.50, 0.27, 0.22), (0.62, 0.40, 0.30), (0.66, 0.55, 0.38), (0.55, 0.52, 0.48), (0.48, 0.30, 0.26), (0.60, 0.34, 0.22)]
TAS = [(0.70, 0.67, 0.60), (0.58, 0.58, 0.60), (0.66, 0.60, 0.50), (0.50, 0.50, 0.52), (0.72, 0.70, 0.64)]
DEPO = [(0.45, 0.30, 0.24), (0.40, 0.33, 0.28), (0.36, 0.38, 0.40), (0.50, 0.36, 0.26), (0.42, 0.26, 0.20)]
VILLA = [(0.82, 0.78, 0.66), (0.78, 0.74, 0.70), (0.70, 0.78, 0.68), (0.85, 0.82, 0.74), (0.66, 0.56, 0.44)]
FABRIKA = [(0.38, 0.27, 0.22), (0.33, 0.28, 0.26), (0.43, 0.30, 0.22), (0.30, 0.26, 0.25)]

TIP = {
    "wicker": dict(w=(9, 15), d=(10, 14), kat=[2, 3, 3, 4], kh=3.5, set=(0.2, 0.9), pal=TUGLA, ana=1),
    "gooseisland": dict(w=(13, 30), d=(10, 16), kat=[1, 2, 2, 3], kh=5.2, set=(0.4, 1.5), pal=DEPO, ana=0),
    "rivernorth": dict(w=(8, 14), d=(9, 13), kat=[3, 3, 4, 4], kh=3.6, set=(0.1, 0.6), pal=TUGLA, ana=1),
    "streeterville": dict(w=(14, 22), d=(12, 18), kat=[4, 5, 6, 7], kh=3.6, set=(0.5, 1.5), pal=TAS, ana=2),
    "humboldt": dict(w=(10, 16), d=(10, 14), kat=[2, 3, 3], kh=3.5, set=(0.6, 2.0), pal=TUGLA, ana=1),
    "bucktown": dict(w=(9, 15), d=(9, 13), kat=[2, 2, 3, 3], kh=3.4, set=(0.2, 0.8), pal=TUGLA, ana=1),
    "oldtown": dict(w=(8, 13), d=(9, 13), kat=[2, 3, 3, 4], kh=3.5, set=(0.1, 0.6), pal=TUGLA, ana=1),
    "lincolnpark": dict(w=(12, 19), d=(11, 15), kat=[2, 3, 3, 4], kh=3.6, set=(1.0, 3.0), pal=VILLA, ana=1),
    "logansquare": dict(w=(11, 17), d=(11, 15), kat=[2, 3, 3], kh=3.6, set=(1.0, 3.0), pal=VILLA + TUGLA[:3], ana=1),
    "ravenswood": dict(w=(10, 18), d=(10, 15), kat=[2, 2, 3], kh=3.6, set=(0.5, 2.0), pal=TUGLA, ana=1),
    "lakeview": dict(w=(10, 15), d=(10, 14), kat=[2, 3, 3, 4], kh=3.5, set=(0.4, 1.2), pal=TUGLA, ana=1),
    "uptown": dict(w=(11, 20), d=(11, 16), kat=[3, 4, 5], kh=3.7, set=(0.2, 0.8), pal=TAS + TUGLA[:3], ana=1),
}
FAB = ("gooseisland", "bucktown", "ravenswood")
FAB_ORAN = {"gooseisland": 0.5, "bucktown": 0.2, "ravenswood": 0.15}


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
    if j.min() < 0 or i.min() < 0 or j.max() >= HN or i.max() >= W:
        return False
    if OCC[j, i].any():
        return False
    j2, i2 = kutu_noktalari(cx, cz, th, w, d, 0.2)
    OCC[np.clip(j2, 0, HN - 1), np.clip(i2, 0, W - 1)] = True
    j3, i3 = kutu_noktalari(cx, cz, th, w, d, 0.0, 0.3)
    LOTMASK[np.clip(j3, 0, HN - 1), np.clip(i3, 0, W - 1)] = True
    return True


def lot_ekle(cx, cz, th, w, d, reg, ana, fab, tp):
    kat = rng.choice(tp["kat"])
    if ana:
        kat += tp["ana"]
    kh, pal = tp["kh"], tp["pal"]
    if fab:
        kat, kh, pal = rng.choice([2, 2, 3]), 5.2, FABRIKA
    lotlar.append({"cx": cx, "cz": cz, "th": th, "w": w, "d": d, "reg": reg, "kat": kat, "kh": kh, "renk": rng.choice(pal), "ana": ana})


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
            if reg0 in FAB and rng.random() < FAB_ORAN[reg0]:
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
                lot_ekle(cx, cz, th, wl - 0.5, d, reg, y["sinif"] == "ana", fab, tp)
                s += wl + rng.uniform(0.2, 1.5)
            else:
                s += 3.5


for sira_no in (0, 1, 2):
    for y in sorted((y for y in yollar if y["sinif"] != "ray"), key=lambda q: (q["sinif"] != "ana", -q["w"])):
        lotla(y, sira_no)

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
        for gz in np.arange(Z0 + 4, ZN1 - 4, 2.0):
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
        if reg in FAB and rng.random() < FAB_ORAN[reg] * 0.8:
            wl0, d0, fab = rng.uniform(24, 38), rng.uniform(14, 20), True
        T = teget[k]
        th0 = math.atan2(-T[1], T[0])
        for sc_, dth in ((1.0, 0.0), (0.8, 0.0), (0.65, 0.0), (0.55, 0.0)):
            th = th0 + dth
            wl, d = wl0 * sc_, d0 * sc_
            if wl < 7 or d < 7:
                continue
            if lot_dene(gx, gz, th, wl, d, reg):
                lot_ekle(gx, gz, th, wl, d, reg, False, fab, tp)
                break

# ---------------- adlı işletmeler ----------------
# (ad, ozel). İsim türü oyun.gd KURAL'ından çıkar (bar, pool, hotel, warehouse, tenement...); kalanı esnaf.
ISIM = {
    "wicker": [("Polish National Alliance", True), ("Wicker Park Bank", False), ("St. Stanislaus Church", False), ("Tavern Pulaski Bar", False), ("Pool Hall Wojcik", False),
               ("Bakery Nowak", False), ("Butcher Zielinski", False), ("Tenement Division", False), ("Tenement Milwaukee", False), ("Tailor Kaminski", False),
               ("Boarding House Krakow", False), ("Soda Fountain Wicker", False), ("Grocer Mazur", False), ("Laundry Vistula", False), ("Print Shop Dziennik", False), ("Hardware Store Lis", False)],
    "gooseisland": [("Island Tannery Office", True), ("Brewery Schoenhofen Warehouse", False), ("Cold Storage Goose", False), ("Grain Elevator North", False), ("Coal Yard Island", False),
                    ("Foundry Kingsbury", False), ("Brick Works Halsted", False), ("Tool & Die Ogden", False), ("Island Bar", False), ("Boarding House Bargemen", False),
                    ("Tenement Island", False), ("Junk Dealer Finn", False), ("Rail Depot North", False), ("Ship Chandler River", False), ("Sweatshop Reilly", False), ("Diner Island", False)],
    "rivernorth": [("Unione Siciliana Hall", True), ("St. Philip Benizi Church", False), ("Little Sicily Bar", False), ("Pool Hall Termini", False), ("Bakery Palermo", False),
                   ("Grocer Lo Cicero", False), ("Tenement Death Corner", False), ("Tenement Oak", False), ("Boarding House Sicilia", False), ("Barber Caruso", False),
                   ("Warehouse Kinzie", False), ("Cannery Siracusa", False), ("Tailor Messina", False), ("Social Club Trinacria", False), ("Smith Ferro", False), ("Soda Fountain Etna", False)],
    "streeterville": [("Drake Tower Hotel", False), ("Lakeshore Trust Bank", False), ("Tribune Courier Tower", False), ("Department Store Wrigley", False), ("Jeweler Peacock", False),
                      ("Club Allerton", False), ("Attorney Crane & Pike", False), ("Hospital Passavant", False), ("Gallery Michigan", False), ("Hotel Lake Shore", False),
                      ("Perfumery Belle", False), ("Chauffeur Garage Ontario", True), ("Watchmaker Brandt", False), ("Diner Streeter", False), ("Boarding House Cap Streeter", False), ("Cinema Esquire", False)],
    "humboldt": [("Humboldt Boathouse", True), ("Bank Scandia", False), ("Church Bethlehem", False), ("Social Hall Viking", False), ("Bakery Swedish", False),
                 ("Grocer Lindqvist", False), ("Tenement Augusta", False), ("Boarding House Fjord", False), ("Tavern Nordic Bar", False), ("Pool Hall Larsen", False),
                 ("Carpenter Haugen", False), ("Tailor Berg", False), ("Drugstore Humboldt", False), ("Soda Fountain Park", False), ("Laundry Norden", False), ("Butcher Olsen", False)],
    "bucktown": [("Bucktown Workers Hall", True), ("Factory Western Wheel", False), ("Foundry Bucktown", False), ("Sweatshop Damen", False), ("Warehouse Cortland", False),
                 ("Tavern Goat Bar", False), ("Pool Hall Kowal", False), ("Tenement Bucktown I", False), ("Tenement Bucktown II", False), ("Boarding House Damen", False),
                 ("Bakery Lenard", False), ("Grocer Sobczak", False), ("Smith Kurek", False), ("Junk Dealer Ziggy", False), ("Laundry Cortland", False), ("Church St. Mary of the Angels", False)],
    "oldtown": [("Germania Club", True), ("Brewery Seipp Warehouse", False), ("Beer Hall Sieben Bar", False), ("Bakery Schulz", False), ("Butcher Kuhn", False),
                ("Church St. Michael", False), ("Pool Hall Bauer", False), ("Tenement Wells", False), ("Boarding House Linden", False), ("Print Shop Abendpost", False),
                ("Watchmaker Vogel", False), ("Tailor Krause", False), ("Grocer Hoffmann", False), ("Soda Fountain Old Town", False), ("Carpenter Wendt", False), ("Diner Sedgwick", False)],
    "lincolnpark": [("S.M.C. Cartage Garage", True), ("Lincoln Park Zoo Office", False), ("Mansion Ogden", False), ("Mansion Arndt", False), ("Club Lincoln", False),
                    ("Hotel Belden", False), ("Library Newberry North", False), ("Bank Lincoln Trust", False), ("Florist Fullerton", False), ("Theater Biograph", False),
                    ("Attorney Hollis", False), ("Jeweler Winslow", False), ("Diner Clark", False), ("Drugstore Halsted", False), ("Boarding House Clark", False), ("Church St. Clement", False)],
    "logansquare": [("Norwegian Lutheran Hall", True), ("Bank Logan", False), ("Mansion Kedzie", False), ("Church Minnekirken", False), ("Tavern Fjord Bar", False),
                    ("Bakery Solvang", False), ("Grocer Hansen", False), ("Tenement Boulevard", False), ("Boarding House Kedzie", False), ("Tailor Moe", False),
                    ("Drugstore Logan", False), ("Pool Hall Torvald", False), ("Soda Fountain Square", False), ("Carpenter Nilsen", False), ("Attorney Dahl", False), ("Florist Palmer", False)],
    "ravenswood": [("Ravenswood Rail Yard Office", True), ("Rail Depot Ravenswood", False), ("Coal Yard Montrose", False), ("Warehouse Lawrence", False), ("Factory Ravenswood Cigar", False),
                   ("Tool & Die Damen", False), ("Bakery Ravenswood", False), ("Grocer Kessler", False), ("Tenement Ravenswood", False), ("Boarding House Station", False),
                   ("Tavern Rail Bar", False), ("Pool Hall Montrose", False), ("Church Ravenswood", False), ("Laundry Lawrence", False), ("Smith Becker", False), ("Diner Ravenswood", False)],
    "lakeview": [("Lakeview Turnverein Hall", True), ("Bank Lakeview", False), ("Church St. Alphonsus", False), ("Bakery Dinkel", False), ("Butcher Gerhardt", False),
                 ("Tavern Schwaben Bar", False), ("Pool Hall Belmont", False), ("Tenement Belmont", False), ("Boarding House Sheffield", False), ("Tailor Hartmann", False),
                 ("Drugstore Lakeview", False), ("Grocer Weiss", False), ("Hardware Store Brandt", False), ("Soda Fountain Belmont", False), ("Laundry Diversey", False), ("Watchmaker Fuchs", False)],
    "uptown": [("Emerald Mill Lounge", True), ("Aragon Ballroom Club", False), ("Uptown Theater", False), ("Hotel Sheridan Plaza", False), ("Cinema Riviera", False),
               ("Jazz Bar Kit Kat", False), ("Pool Hall Broadway", False), ("Bank Uptown", False), ("Diner Lawrence", False), ("Soda Fountain Wilson", False),
               ("Boarding House Broadway", False), ("Tenement Wilson", False), ("Tailor Arnstein", False), ("Jeweler Uptown", False), ("Department Store Goldblatt", False), ("Drugstore Broadway", False)],
}
atama = {}
for reg in BOL:
    L = [l for l in lotlar if l["reg"] == reg]
    ms = BOL[reg]
    mx, mz = (ms["x0"] + ms["x1"]) / 2, (ms["z0"] + ms["z1"]) / 2
    ozel = [b for b in ISIM[reg] if b[1]]
    norm = [b for b in ISIM[reg] if not b[1]]
    L.sort(key=lambda l: (l["cx"] - mx) ** 2 + (l["cz"] - mz) ** 2)
    print("%-14s lot %3d  işletme %2d" % (reg, len(L), len(ISIM[reg])))
    for b in ozel:
        atama[id(L.pop(0))] = b
    ana_l = [l for l in L if l["ana"]]
    diger = [l for l in L if not l["ana"]]
    rng.shuffle(ana_l)
    rng.shuffle(diger)
    havuz = ana_l[:10] + diger
    for b in norm:
        if havuz:
            atama[id(havuz.pop(0))] = b

# ---------------- tscn ----------------
yeni = []
sayac = 8000
adsay = 0


def temiz_ad(s):
    return re.sub(r"[^A-Za-z0-9_]", "", s.replace(" ", "_").replace("'", "").replace("&", "and"))


for l in lotlar:
    # cephe (+Z) yola baksın: 4 yönden yola en yakın olanı seç (kutu aynı yeri kaplar)
    dist, k = agac_.query([l["cx"], l["cz"]])
    n = ornek[k] - np.array([l["cx"], l["cz"]])
    n /= (np.hypot(*n) + 1e-9)
    en_iyi, ps, w_, d_ = -9, l["th"], l["w"], l["d"]
    for q in range(4):
        psi = l["th"] + q * math.pi / 2
        dot = math.sin(psi) * n[0] + math.cos(psi) * n[1]
        if dot > en_iyi:
            en_iyi, ps = dot, psi
            w_, d_ = (l["w"], l["d"]) if q % 2 == 0 else (l["d"], l["w"])
    c, s = math.cos(ps), math.sin(ps)
    zem = [yuk(l["cx"] + sx * w_ / 2 * c + sz * d_ / 2 * s, l["cz"] - sx * w_ / 2 * s + sz * d_ / 2 * c)
           for sx in (-1, 0, 1) for sz in (-1, 0, 1)]
    taban_y = min(zem) - 0.25
    h = l["kat"] * l["kh"] + 1.0 + (max(zem) - taban_y)
    r, g, b = l["renk"]
    b_ = atama.get(id(l))
    if b_:
        adsay += 1
        ad, ozel, dol = b_[0], b_[1], False
        isim = "%s_%s" % (temiz_ad(ad), l["reg"][:4])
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
    blok += "boyut = Vector3(%.2f, %.2f, %.2f)\nrenk = Color(%.3f, %.3f, %.3f, 1)\n" % (w_, h, d_, r, g, b)
    yeni.append(blok.rstrip("\n"))
s_ = TSCN.read_text(encoding="utf-8")
editable = re.findall(r"^\[editable [^\n]*\]\s*$", s_, flags=re.M)
s_ = re.sub(r"^\[editable [^\n]*\]\s*$", "", s_, flags=re.M).rstrip("\n")
TSCN.write_text(s_ + "\n\n" + "\n\n".join(yeni) + "\n\n" + "\n".join(editable) + "\n", encoding="utf-8")
print("yeni parsel:", len(lotlar), "adlı:", adsay, "dolgu:", sayac - 8000)

# ---------------- doku ----------------
tex = np.zeros((HN, W, 3), np.float32)
ci = gurultu(3, 1.0)
tex[:] = np.array([74, 104, 62], np.float32) + ci[..., None] * np.array([6, 7, 5])
ZEMIN_R = np.array([112, 104, 92], np.float32) + gurultu(1.2, 1.0)[..., None] * 4
birlesim = np.zeros((HN, W), bool)
for k, b in BOL.items():
    birlesim[(XX >= b["x0"]) & (XX <= b["x1"]) & (ZZ >= b["z0"]) & (ZZ <= b["z1"])] = True
tex[birlesim] = ZEMIN_R[birlesim]
bos = birlesim & ~OCC & ~KALDIR & ~RAY & ~LOTMASK & ~SU
dist = ndi.distance_transform_edt(bos) / S
park = ndi.binary_dilation(dist >= 4.5, iterations=int(4.5 * S)) & bos
lab, n = ndi.label(park)
alan = ndi.sum(park, lab, range(1, n + 1)) / (S * S)
park = np.isin(lab, [k + 1 for k in range(n) if alan[k] > 160])
park |= PARKM & ~KALDIR & ~RAY & ~SU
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
yeni_r = np.array(im)
eski_r = np.array(Image.open(RENK).convert("RGB"))
assert eski_r.shape[:2] == (int(EDER * S), W)
son = np.zeros((H, W, 3), np.uint8)
son[OFS:] = eski_r
js = int((SINIR - Z0) * S)
son[:js] = yeni_r[:js]
Image.fromarray(son, "RGB").save(RENK)

# ---------------- lamba, ağaç ----------------
lamba, agac = [], []


def yolda(x, z):
    j, i = int((z - Z0) * S), int((x - X0) * S)
    return not (0 <= j < HN and 0 <= i < W) or ASFALT[j, i] or RAY[j, i] or SU[j, i] or LOTMASK[j, i] or OCC[j, i] and not KALDIR[j, i] and not PARKM[j, i]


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
                if not yolda(q[0], q[1]) and inreg(q[0], q[1]) and q[1] < SINIR - 3:
                    lst.append([round(float(q[0]), 1), round(float(q[1]), 1)])
            sira_ += 1
            s0 += adim
pj, pi = np.where(park)
if len(pj):
    for _ in range(int(park.sum() / (S * S) / 55)):
        k = rng.randrange(len(pj))
        agac.append([round(float(X0 + pi[k] / S), 1), round(float(Z0 + pj[k] / S), 1)])
for k, (a, b, c, d_) in PARK.items():   # büyük parklar: sık ağaç
    for _ in range(int((c - a) * (d_ - b) / 140)):
        x, z = rng.uniform(a + 3, c - 3), rng.uniform(b + 3, d_ - 3)
        j, i = int((z - Z0) * S), int((x - X0) * S)
        if not KALDIR[j, i] and not SU[j, i]:
            agac.append([round(x, 1), round(z, 1)])
sk = json.loads(SOKAK.read_text(encoding="utf-8"))
sk["lamba"] += lamba
sk["agac"] += agac
sk["iskele"] += guverte
SOKAK.write_text(json.dumps(sk), encoding="utf-8")
ya = json.loads(YOLAG.read_text(encoding="utf-8"))
ya += [{"pts": [[round(float(x), 1), round(float(z), 1)] for x, z in y["pts"]], "w": y["w"], "sinif": y["sinif"]}
       for y in yollar if y["sinif"] != "ray"]
YOLAG.write_text(json.dumps(ya), encoding="utf-8")
print("yol:", len(yollar), "lamba:", len(lamba), "agac:", len(agac), "köprü:", len(guverte))

# ---------------- bolgeler.json, yol_mahalle.json ----------------
for k, b in BOL.items():
    bol_eski[k] = {"ad": b["ad"], "x0": b["x0"], "x1": b["x1"], "z0": b["z0"], "z1": b["z1"],
                   "poly": [[b["x0"], b["z0"]], [b["x1"], b["z0"]], [b["x1"], b["z1"]], [b["x0"], b["z1"]]]}
BOLJ.write_text(json.dumps(bol_eski, indent=1, ensure_ascii=False), encoding="utf-8")
ay = json.loads(AYAR.read_text(encoding="utf-8"))
YM = {
    "wicker": ("polis_kulesi", "asfalt_tugla", False), "gooseisland": ("polis_kulesi", "kaldirim_tasi", False),
    "rivernorth": ("polis_kulesi", "toprak_kaldirim_tasi", False), "streeterville": ("isik", "asfalt", True),
    "humboldt": ("polis_kulesi", "asfalt", False), "bucktown": ("polis_kulesi", "toprak_kaldirim_tasi", False),
    "oldtown": ("polis_kulesi", "asfalt_tugla", True), "lincolnpark": ("isik", "asfalt", True),
    "logansquare": ("isik", "asfalt", False), "ravenswood": ("polis_kulesi", "kaldirim_tasi", False),
    "lakeview": ("isik", "asfalt_tugla", True), "uptown": ("isik", "asfalt", True),
}
for k, (kt, kp, tr) in YM.items():
    ay["mahalle"][k] = {"kontrol": kt, "kaplama": kp, "tramvay": tr}
AYAR.write_text(json.dumps(ay, indent=1, ensure_ascii=False), encoding="utf-8")
print("bitti")
