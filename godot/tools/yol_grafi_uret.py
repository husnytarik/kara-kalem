#!/usr/bin/env python3
"""yol_ag.json (çizgiler) -> data/yol_grafi.json (düğüm + kenar + kavşak kontrolü) + doğrulama + önizleme.

Kullanım (godot/ klasöründen):  python tools/yol_grafi_uret.py [--png onizleme.png]
Mahalle ayarları (kontrol türü, kaplama, tramvay) data/yol_mahalle.json içinde; elle düzenlenir.
Çıktı her çalıştırmada yeniden üretilir (yol_ag.json tek kaynak).
"""
import json, math, sys, os
from collections import defaultdict, Counter

KOK = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
YOL = os.path.join(KOK, "data", "yol_ag.json")
BOLGE = os.path.join(KOK, "data", "bolgeler.json")
AYAR = os.path.join(KOK, "data", "yol_mahalle.json")
CIKTI = os.path.join(KOK, "data", "yol_grafi.json")

KUME_R = 12.0       # bu yarıçaptaki kesişimler tek kavşak
UC_R = 4.0          # uç noktası başka çizgiye bu kadar yakınsa T kavşağı
EK, DORT_SERIT = 2.2, 13.0

VARSAYILAN_AYAR = {
    "_not": "kontrol: polis_kulesi | isik | yok.  kaplama: asfalt | asfalt_tugla | kaldirim_tasi | toprak_kaldirim_tasi. tramvay: bu mahallenin ana caddelerinde ray olsun mu.",
    "varsayilan": {"kontrol": "polis_kulesi", "kaplama": "asfalt", "tramvay": False},
    "mahalle": {
        "downtown":    {"kontrol": "isik", "kaplama": "asfalt_tugla", "tramvay": True},
        "goldcoast":   {"kontrol": "isik", "kaplama": "asfalt", "tramvay": False},
        "hilltop":     {"kontrol": "isik", "kaplama": "asfalt", "tramvay": False},
        "eastside":    {"kontrol": "isik", "kaplama": "asfalt_tugla", "tramvay": True},
        "southside":   {"kontrol": "polis_kulesi", "kaplama": "toprak_kaldirim_tasi", "tramvay": True},
        "flats":       {"kontrol": "polis_kulesi", "kaplama": "toprak_kaldirim_tasi", "tramvay": False},
        "docks":       {"kontrol": "polis_kulesi", "kaplama": "kaldirim_tasi", "tramvay": False},
        "littleitaly": {"kontrol": "polis_kulesi", "kaplama": "asfalt_tugla", "tramvay": False},
        "chinatown":   {"kontrol": "polis_kulesi", "kaplama": "asfalt_tugla", "tramvay": False},
        "pilsen":      {"kontrol": "polis_kulesi", "kaplama": "toprak_kaldirim_tasi", "tramvay": False},
        "bridgeport":  {"kontrol": "polis_kulesi", "kaplama": "toprak_kaldirim_tasi", "tramvay": False},
        "stockyards":  {"kontrol": "polis_kulesi", "kaplama": "kaldirim_tasi", "tramvay": False},
    },
}


def seg_kesisim(a, b, c, d):
    """AB ile CD kesişimi -> nokta ya da None."""
    r = (b[0] - a[0], b[1] - a[1]); s = (d[0] - c[0], d[1] - c[1])
    den = r[0] * s[1] - r[1] * s[0]
    if abs(den) < 1e-9:
        return None
    qp = (c[0] - a[0], c[1] - a[1])
    t = (qp[0] * s[1] - qp[1] * s[0]) / den
    u = (qp[0] * r[1] - qp[1] * r[0]) / den
    if -1e-9 <= t <= 1 + 1e-9 and -1e-9 <= u <= 1 + 1e-9:
        return (a[0] + t * r[0], a[1] + t * r[1])
    return None


def nokta_seg_yakin(p, a, b):
    """p'nin AB doğru parçasına en yakın noktası ve mesafesi."""
    ab = (b[0] - a[0], b[1] - a[1]); L2 = ab[0] ** 2 + ab[1] ** 2
    t = 0 if L2 == 0 else max(0, min(1, ((p[0] - a[0]) * ab[0] + (p[1] - a[1]) * ab[1]) / L2))
    q = (a[0] + t * ab[0], a[1] + t * ab[1])
    return q, math.hypot(p[0] - q[0], p[1] - q[1])


def poligon_icinde(p, poly):
    x, y = p; ic = False; n = len(poly)
    for i in range(n):
        x1, y1 = poly[i]; x2, y2 = poly[(i + 1) % n]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            ic = not ic
    return ic


def mahalle_bul(p, bolgeler):
    for k, b in bolgeler.items():
        if poligon_icinde(p, b["poly"]):
            return k
    # poligon dışı: en yakın merkez
    en, ed = None, 1e18
    for k, b in bolgeler.items():
        cx, cz = (b["x0"] + b["x1"]) / 2, (b["z0"] + b["z1"]) / 2
        d = math.hypot(p[0] - cx, p[1] - cz)
        if d < ed:
            en, ed = k, d
    return en


def uzunluk(pts):
    return sum(math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1]) for i in range(len(pts) - 1))


def main():
    yollar = json.load(open(YOL, encoding="utf-8"))
    bolgeler = json.load(open(BOLGE, encoding="utf-8"))
    if not os.path.exists(AYAR):
        json.dump(VARSAYILAN_AYAR, open(AYAR, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    ayar = json.load(open(AYAR, encoding="utf-8"))

    # 1) kesişimler: (yol_a, parametre_a), (yol_b, parametre_b), nokta
    # parametre = segment indeksi + kesir (yol boyunca sıralama için)
    bulgu = []   # (nokta, [(yol, par), (yol, par)])
    hucre = defaultdict(list)
    for yi, y in enumerate(yollar):
        P = y["pts"]
        for si in range(len(P) - 1):
            for cx in range(int(min(P[si][0], P[si + 1][0]) // 40), int(max(P[si][0], P[si + 1][0]) // 40) + 1):
                for cz in range(int(min(P[si][1], P[si + 1][1]) // 40), int(max(P[si][1], P[si + 1][1]) // 40) + 1):
                    hucre[(cx, cz)].append((yi, si))
    gorulen = set()
    for lst in hucre.values():
        for i in range(len(lst)):
            for j in range(i + 1, len(lst)):
                (ya, sa), (yb, sb) = lst[i], lst[j]
                if ya == yb or (ya, sa, yb, sb) in gorulen:
                    continue
                gorulen.add((ya, sa, yb, sb))
                Pa, Pb = yollar[ya]["pts"], yollar[yb]["pts"]
                k = seg_kesisim(Pa[sa], Pa[sa + 1], Pb[sb], Pb[sb + 1])
                if k:
                    la = math.hypot(k[0] - Pa[sa][0], k[1] - Pa[sa][1]) / max(1e-9, math.hypot(Pa[sa + 1][0] - Pa[sa][0], Pa[sa + 1][1] - Pa[sa][1]))
                    lb = math.hypot(k[0] - Pb[sb][0], k[1] - Pb[sb][1]) / max(1e-9, math.hypot(Pb[sb + 1][0] - Pb[sb][0], Pb[sb + 1][1] - Pb[sb][1]))
                    bulgu.append((k, [(ya, sa + la), (yb, sb + lb)]))
    # T kavşakları: uç nokta başka çizgiye değiyor ama kesişmiyor
    for yi, y in enumerate(yollar):
        P = y["pts"]
        for ucn, ui in ((0, 0), (1, len(P) - 1)):
            u = P[ui]
            for yj, z in enumerate(yollar):
                if yj == yi:
                    continue
                Q = z["pts"]
                for sj in range(len(Q) - 1):
                    q, d = nokta_seg_yakin(u, Q[sj], Q[sj + 1])
                    if d <= UC_R:
                        lb = math.hypot(q[0] - Q[sj][0], q[1] - Q[sj][1]) / max(1e-9, math.hypot(Q[sj + 1][0] - Q[sj][0], Q[sj + 1][1] - Q[sj][1]))
                        bulgu.append((q, [(yi, float(ui)), (yj, sj + lb)]))
                        break

    # 2) kümele (union-find, KUME_R)
    n = len(bulgu); ata = list(range(n))
    def bul(x):
        while ata[x] != x:
            ata[x] = ata[ata[x]]; x = ata[x]
        return x
    izgara = defaultdict(list)
    for i, (p, _) in enumerate(bulgu):
        izgara[(int(p[0] // KUME_R), int(p[1] // KUME_R))].append(i)
    for i, (p, _) in enumerate(bulgu):
        cx, cz = int(p[0] // KUME_R), int(p[1] // KUME_R)
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                for j in izgara.get((cx + dx, cz + dz), []):
                    if j > i and math.hypot(p[0] - bulgu[j][0][0], p[1] - bulgu[j][0][1]) <= KUME_R:
                        ata[bul(i)] = bul(j)
    kume = defaultdict(list)
    for i in range(n):
        kume[bul(i)].append(i)

    dugumler = []     # {id, p, tur}
    # her yol için (par, dugum_id) listesi
    yol_dugum = defaultdict(list)
    for idx in kume.values():
        cx = sum(bulgu[i][0][0] for i in idx) / len(idx); cz = sum(bulgu[i][0][1] for i in idx) / len(idx)
        did = len(dugumler)
        dugumler.append({"id": did, "p": [round(cx, 1), round(cz, 1)], "tur": "kavsak"})
        for i in idx:
            for yi, par in bulgu[i][1]:
                yol_dugum[yi].append((par, did))

    # 3) uç noktalar -> çıkmaz düğümü (bir kavşağa bağlanmadıysa)
    for yi, y in enumerate(yollar):
        P = y["pts"]
        for par, ui in ((0.0, 0), (float(len(P) - 1), len(P) - 1)):
            if any(abs(pp - par) < 1e-6 or (math.hypot(dugumler[d]["p"][0] - P[ui][0], dugumler[d]["p"][1] - P[ui][1]) <= KUME_R) for pp, d in yol_dugum[yi]):
                continue
            did = len(dugumler)
            dugumler.append({"id": did, "p": [round(P[ui][0], 1), round(P[ui][1], 1)], "tur": "cikmaz"})
            yol_dugum[yi].append((par, did))

    # 4) kenarlara böl
    kenarlar = []
    for yi, y in enumerate(yollar):
        P = y["pts"]
        # aynı düğümü iki kez aynı noktaya yakın saymayı engelle, par'a göre sırala
        hit = sorted(yol_dugum[yi])
        temiz = []
        for par, d in hit:
            if temiz and temiz[-1][1] == d:
                continue
            temiz.append((par, d))
        for (p0, d0), (p1, d1) in zip(temiz, temiz[1:]):
            if d0 == d1:
                continue
            def nokta(par):
                si = min(int(par), len(P) - 2); f = par - si
                return [P[si][0] + f * (P[si + 1][0] - P[si][0]), P[si][1] + f * (P[si + 1][1] - P[si][1])]
            pts = [nokta(p0)]
            for k in range(int(math.floor(p0)) + 1, int(math.ceil(p1))):
                if p0 < k < p1:
                    pts.append(P[k])
            pts.append(nokta(p1))
            # uçları düğüm merkezine oturt
            pts[0] = dugumler[d0]["p"][:]; pts[-1] = dugumler[d1]["p"][:]
            L = uzunluk(pts)
            mid = pts[len(pts) // 2] if len(pts) % 2 else [(pts[len(pts) // 2 - 1][0] + pts[len(pts) // 2][0]) / 2, (pts[len(pts) // 2 - 1][1] + pts[len(pts) // 2][1]) / 2]
            m = mahalle_bul(mid, bolgeler)
            a = {**ayar["varsayilan"], **ayar["mahalle"].get(m, {})}
            w = float(y["w"]); asf = w + EK
            kenarlar.append({
                "id": len(kenarlar), "a": d0, "b": d1, "yol": yi,
                "sinif": y["sinif"], "w": w, "asfalt": round(asf, 1),
                "serit": 4 if asf >= DORT_SERIT else 2,     # toplam (iki yön)
                "tek_yon": False, "mahalle": m, "kaplama": a["kaplama"],
                "tramvay": bool(a["tramvay"] and y["sinif"] == "ana"),
                "kaldirim_sol": True, "kaldirim_sag": True,
                "uzunluk": round(L, 1),
                "pts": [[round(q[0], 1), round(q[1], 1)] for q in pts],
            })

    # 5) kavşak kontrolü + yaklaşma yönleri
    bagli = defaultdict(list)
    for e in kenarlar:
        bagli[e["a"]].append(e["id"]); bagli[e["b"]].append(e["id"])
    for d in dugumler:
        d["kenarlar"] = bagli[d["id"]]
        d["derece"] = len(bagli[d["id"]])
        d["mahalle"] = mahalle_bul(d["p"], bolgeler)
        yaklasma = []
        for eid in bagli[d["id"]]:
            e = kenarlar[eid]
            pts = e["pts"] if e["a"] == d["id"] else e["pts"][::-1]
            # düğümden en az 6 m ötedeki ilk noktaya doğru
            hedef = pts[-1]
            for q in pts[1:]:
                if math.hypot(q[0] - pts[0][0], q[1] - pts[0][1]) >= 6:
                    hedef = q; break
            ang = math.degrees(math.atan2(hedef[1] - pts[0][1], hedef[0] - pts[0][0]))
            yaklasma.append({"kenar": eid, "aci": round(ang, 1)})
        d["yaklasma"] = yaklasma
        a = {**ayar["varsayilan"], **ayar["mahalle"].get(d["mahalle"], {})}
        d["kontrol"] = a["kontrol"] if d["derece"] >= 3 else "yok"

    # 6) doğrulama
    rapor = []
    # bağlantılılık
    komsu = defaultdict(set)
    for e in kenarlar:
        komsu[e["a"]].add(e["b"]); komsu[e["b"]].add(e["a"])
    gez, bilesen = set(), []
    for d in dugumler:
        if d["id"] in gez:
            continue
        st, c = [d["id"]], []
        gez.add(d["id"])
        while st:
            x = st.pop(); c.append(x)
            for y in komsu[x]:
                if y not in gez:
                    gez.add(y); st.append(y)
        bilesen.append(c)
    bilesen.sort(key=len, reverse=True)
    kisa = [e["id"] for e in kenarlar if e["uzunluk"] < 3.0]
    ayni = [e["id"] for e in kenarlar if e["a"] == e["b"]]
    cift = Counter((min(e["a"], e["b"]), max(e["a"], e["b"])) for e in kenarlar)
    kopya = [k for k, v in cift.items() if v > 1]
    yakin = []
    for i in range(len(dugumler)):
        for j in range(i + 1, len(dugumler)):
            if math.hypot(dugumler[i]["p"][0] - dugumler[j]["p"][0], dugumler[i]["p"][1] - dugumler[j]["p"][1]) < 6:
                yakin.append((i, j))
    dereceler = Counter(d["derece"] for d in dugumler)
    kontrol = Counter(d["kontrol"] for d in dugumler)
    km = Counter(d["mahalle"] for d in dugumler if d["kontrol"] != "yok")
    rapor += [
        f"yol çizgisi: {len(yollar)}  düğüm: {len(dugumler)}  kenar: {len(kenarlar)}",
        f"derece dağılımı: {dict(sorted(dereceler.items()))}",
        f"kavşak kontrolü: {dict(kontrol)}",
        f"bağlı bileşen: {len(bilesen)} (en büyük {len(bilesen[0])} düğüm; diğerleri {[len(c) for c in bilesen[1:8]]})",
        f"3 m'den kısa kenar: {len(kisa)} {kisa[:10]}",
        f"kendine dönen kenar: {len(ayni)}",
        f"aynı çifti bağlayan çoklu kenar: {len(kopya)} {kopya[:10]}",
        f"6 m'den yakın düğüm çifti: {len(yakin)} {yakin[:10]}",
        f"mahalle başına kontrollü kavşak: {dict(km)}",
    ]
    cikti = {"surum": 1, "kaynak": "yol_ag.json", "dugumler": dugumler, "kenarlar": kenarlar}
    json.dump(cikti, open(CIKTI, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    print("\n".join(rapor))
    print("yazıldı:", CIKTI, f"({os.path.getsize(CIKTI) // 1024} KB)")

    if "--png" in sys.argv:
        onizleme(sys.argv[sys.argv.index("--png") + 1], dugumler, kenarlar, bilesen)


def onizleme(yol, dugumler, kenarlar, bilesen):
    from PIL import Image, ImageDraw
    xs = [q[0] for e in kenarlar for q in e["pts"]]; zs = [q[1] for e in kenarlar for q in e["pts"]]
    x0, x1, z0, z1 = min(xs) - 20, max(xs) + 20, min(zs) - 20, max(zs) + 20
    W = 1800; s = W / (x1 - x0); H = int((z1 - z0) * s)
    im = Image.new("RGB", (W, H), (24, 24, 28)); dr = ImageDraw.Draw(im)
    T = lambda p: ((p[0] - x0) * s, (p[1] - z0) * s)
    ana = set(bilesen[0])
    for e in kenarlar:
        col = {"asfalt": (150, 150, 160), "asfalt_tugla": (190, 120, 100), "kaldirim_tasi": (120, 150, 190), "toprak_kaldirim_tasi": (170, 140, 90)}.get(e["kaplama"], (150, 150, 150))
        if e["a"] not in ana:
            col = (255, 60, 60)
        dr.line([T(q) for q in e["pts"]], fill=col, width=max(1, int(e["asfalt"] * s * 0.7)))
        if e["tramvay"]:
            dr.line([T(q) for q in e["pts"]], fill=(240, 220, 80), width=1)
    for d in dugumler:
        x, y = T(d["p"]); r = 5 if d["kontrol"] != "yok" else 3
        col = {"isik": (60, 220, 90), "polis_kulesi": (80, 140, 255), "yok": (230, 230, 230)}[d["kontrol"]]
        if d["tur"] == "cikmaz":
            col = (255, 160, 0)
        dr.ellipse([x - r, y - r, x + r, y + r], fill=col)
    im.save(yol)
    print("önizleme:", yol)


if __name__ == "__main__":
    main()
