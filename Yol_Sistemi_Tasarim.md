# Kara Kalem — Yol ve Trafik Sistemi: Araştırma + Tasarım

Hazırlayan: Claude · Durum: ÖNERİ (kod yazılmadı). Önce 1920'lerin gerçeği, sonra oyundaki mevcut durum, sonra hedef sistem, sonra senin hazırlayacağın modeller.

---

## 1. Tarihsel araştırma (1920'ler Amerikan şehri / Chicago)

| Konu | Bulgu | Oyuna etkisi |
|---|---|---|
| Trafik ışığı | İlk elektrikli ışık Cleveland 1914; dört yönlü üç renkli ışık Detroit 1920 (Potts); Los Angeles Ekim 1920; Garrett Morgan patenti 1923; 1920'lerin sonunda çoğu şehirde zamanlı sistemler. | 1920 başında ışık **nadir**. |
| Chicago | Michigan Ave'de ilk ışıklar **1924** (Hertz bağışı), 1926'da City Hall'dan merkezi kontrollü sistem haberi. Kaynaklar 1924/1926 konusunda tam örtüşmüyor. Chicago'da 1910'da yazılı "Stop/Proceed" levha sistemi denendi. | Oyun 1920'de başlıyor → ışıklar zaman çizelgesiyle gelmeli. |
| Trafik kulesi | 1910'lar-20'lerde polis, kavşağın ortasındaki **kuleden** (kulübe) trafiği el/levha ile yönetiyordu (Detroit, New York 5. Cadde, Chicago). | 1920–24 arası ana kontrol: **polis + kule**. |
| Kimler kullanıyor | Otomobil + at arabası + tramvay + yaya + el arabası + çocuk aynı caddede. Tramvay raya bağlı, öncelikli. | Karma trafik gerekli. |
| Yaya hakkı | 1920'ler öncesi yaya geçiş önceliği genelde yayadaydı, her yerden karşıya geçilirdi. "Jaywalking" ilk 1912'de Kansas City'de suç oldu, 1920'lerde otomobil lobisiyle yaygınlaştı. | Yayalar kavşak dışından da geçer, ama polisin önünde beklerler. Dönem ilerledikçe "kurallı yaya" artar. |
| Hız / kural | Hız sınırı gevşek; Cincinnati 1923'te 25 mph sınırlayıcıyı reddetti. Şerit çizgisi, dur levhası yoktu (Kansas City örneği). | Çizgiler zamanla gelir; başlangıçta çok az. |
| Kaplama | Bu araştırmada kesin kaynak bulamadım. Genel bilgi: kaldırım taşı/kafa taşı, tuğla, ahşap blok, yeni asfalt/beton karışık; semt zenginliğine göre değişir. **Doğrulanmadı — modelleri hazırlarken görsel arşivlerden teyit et.** | Kaplama mahalleye göre değişsin. |

Kaynaklar: [Wikipedia – traffic lights](https://en.wikipedia.com/wiki/History_of_traffic_lights) · [History.com](https://www.history.com/this-day-in-history/first-electric-traffic-signal-installed) · [WSU kısa tarih](https://magazine.wsu.edu/web-extra/traffic-signals-a-brief-history/) · [Henry Ford – trafik kulesi, Detroit 1922](https://www.thehenryford.org/collections/explore/artifact/139822) · [Untapped Cities – 5. Cadde kuleleri](https://www.untappedcities.com/vintage-photos-1920s-traffic-towers-along-fifth-avenue/) · [Smithsonian – When Pedestrians Ruled the Streets](https://www.smithsonianmag.com/innovation/when-pedestrians-ruled-streets-180953396/?all) · [JSTOR Daily – jaywalking](https://daily.jstor.org/jay-walking-and-the-fight-for-the-streets) · [MIT Press – araçlar "tehlikeli davetsiz"](https://thereader.mitpress.mit.edu/when-cities-treated-cars-as-dangerous-intruders) · [Chicago Hafıza Ansiklopedisi](https://encyclopedia.chicagohistory.org/pages/1203.html)

**Sonuç:** "Işık var mıydı?" → 1920'de çok az, 1924–26'dan sonra yaygın. Bu yüzden trafik kontrolü **dönem paketinin bir parçası** olmalı (bkz. §3.1), sabit kodlanmamalı.

---

## 2. Oyundaki mevcut durum (koddan)

- **Yol verisi:** [yol_ag.json](godot/data/yol_ag.json) — 156 çizgi (polyline), her birinde `w` (6–14 m), `sinif`. Genişlik/şerit sayısı [yol_olcu.gd](godot/scripts/core/yol_olcu.gd)'den türetiliyor.
- **Görsel:** [yol_seritleri.gd](godot/scripts/core/yol_seritleri.gd) çizgilerden asfalt/kaldırım/bordür/orta çizgi mesh'i üretiyor. Tek malzeme (asfalt), kavşaklar çizgilerin üst üste binmesiyle çıkıyor (yuvarlatılmış köşe yok).
- **Trafik:** [trafik.gd](godot/scripts/core/trafik.gd) kavşakları geometriden buluyor, iki eksenli 24 sn'lik sabit ışık döngüsü; [yayalar.gd](godot/scripts/core/yayalar.gd) 22 araba + 60 yaya; ajanlar yol çizgisinde ilerliyor, öndeki arabaya 7 m bakıp duruyor. Şerit değiştirme, sollama, öncelik, tramvay, at arabası yok. Her şey sadece oyuncunun 110 m çevresinde.
- **Oyuncu yürümesi:** [harita.gd](godot/scripts/core/harita.gd) `yol_bul` → 1 m'lik **AStarGrid2D**, binalar "dolu hücre". Yol/kaldırım **tercih edilmiyor**: en kısa mesafe nerede ise oradan gider → binaların arasındaki dar boşluklara girer, sıkışır. Kapıya gitme `kapi_nokta` ile en yakın açık hücre.
- **Proplar:** [StreetProps_1920s.glb](godot/assets/environment/props/StreetProps_1920s.glb) içinde 19 parça: ArmLamp, DoubleGlobeLamp, GasLamp, UtilityPole, StreetSign, StreetClock, FireHydrant, FireAlarmBox, MailBox, LetterChute, LitterBin, Bench, Bollard, Newsstand, BarberPole, ManholeCover, SiameseConnection, DisplayWall, Sidewalk.

**Temel sorun:** Yol, *çizilen bir çizgi*; sistem onu bir **ağ** olarak bilmiyor. Araç, yaya, oyuncu ve görsel birbirinden bağımsız hesaplıyor. Bu yüzden ışık, şerit, sıkışma, kaldırım hep yama.

---

## 3. Hedef mimari

### 3.1 Dönem paketi (era pack) — dönem değişimine hazırlık

Tüm "döneme ait" şeyler kodda değil **veride**:

```
data/donem/1920.json     (ileride 1900.json, 1950.json, antik.json ...)
{
  "ad": "1920'ler Chicago",
  "zaman_cizelgesi": [                      // oyun içi yıla göre kademeli değişim
    {"yil":1920, "kontrol":["polis_kulesi","el_isareti"]},
    {"yil":1924, "kontrol":["polis_kulesi","uc_renkli_isik_ana_cadde"]},
    {"yil":1926, "kontrol":["uc_renkli_isik_senkron"]}
  ],
  "arac_karisimi": {"model_t":0.35,"taksi":0.1,"kamyon":0.1,"at_arabasi":0.2,"tramvay":"raylar","el_arabasi":0.1,...},
  "kaplama": {"downtown":"asfalt_tugla","docks":"kaldirim_tasi","slum":"toprak_kaldirim_tasi"},
  "yaya_kurallari": {"yol_disi_gecis":0.6, "polisi_bekle":true},
  "prop_seti": "StreetProps_1920s",
  "arac_seti": "Vehicles_1920s",
  "levha_stili": "1920_emaye",
  "serit_cizgisi_yil": 1925
}
```

Kod yalnızca şunu bilir: "kontrol türü listesi", "araç karışımı", "kaplama adı → malzeme". Antik döneme geçince: kontrol = `[]`, araç = `[öküz arabası, yaya, at]`, kaplama = `toprak/kaldırım taşı`, kaldırım yok. Aynı yol motoru çalışır.

### 3.2 Tek gerçek kaynak: yol GRAFİĞİ

`yol_ag.json` (çizgiler) yerine, bir derleme adımıyla üretilen **grafik** (`data/yol_grafi.json`):

- **Düğüm (node):** kavşak, çıkmaz, köprü başı, kapı noktası.
- **Kenar (edge):** bir yol parçası: polyline + `sinif` (ana cadde/ara sokak/servis yolu/köprü), `serit_sayisi`, `tek_yon`, `kaplama`, `tramvay_var`, `kaldirim_sag/sol`.
- **Kavşak nesnesi:** bağlı kenarlar, her giriş için `kontrol` (polis_kulesi / ışık / dur / hiçbiri), dönüş izinleri.
- **Yaya kenarları:** kaldırım şeritleri + karşıya geçiş kenarları (kavşak köşeleri arası + orta blok geçişleri).
- **Kapı bağlantıları:** her bina kapısı → en yakın kaldırım düğümüne kenar.

Üretim: bugünkü `yol_ag.json`'dan otomatik (kavşak bulma kodu zaten var, trafik.gd'de). Sonra elle düzeltme için editör yardımcı (basit overlay). Grafik üzerinde bütün sistemler çalışır:

```
            yol grafiği
        ┌───────┼────────────┬──────────────┐
   araç şeritleri   yaya ağı     görsel mesh      kontrol (ışık/polis)
   (trafik)        (yaya+oyuncu) (yol/kaldırım)   (kavşak durum makinesi)
```

### 3.3 Hareket / navigasyon

**Oyuncu ve yayalar → yaya ağı:**
1. Hedef bina kapısı → kapı kenarıyla en yakın kaldırım düğümüne.
2. Uzun mesafe: yaya grafiğinde A* (maliyet: kaldırım 1.0, geçit 1.2, yol ortasında yürüme 3.0, bahçe/boş arazi 2.5, ara sokak 1.5).
3. Son 10–20 m ve serbest bölge: mevcut 1 m ızgara (kapı yaklaşımı için).
Sonuç: kaldırımdan yürür, sadece geçitten (ya da dönem kuralı izin veriyorsa kavşak dışından) karşıya geçer, binalar arasındaki boşluğa sapmaz. "Sıkışma" biter çünkü yol hep graftan gelir; ızgara sadece son adımdadır. Sıkışma yine olursa: yol üzerinde ilerleme izleyici (1.5 sn'de <0.3 m → yeniden yol hesabı).

**Araçlar → şerit grafiği:**
- Her yol kenarı her yön için şerit(ler)e bölünür, kavşakta "bağlantı" kenarları (düz/sağ/sol, yay olarak) üretilir → araç dönüşte düzgün yay çizer.
- Takip modeli: IDM-benzeri (hız, öndeki araç mesafesi, hedef hız) — mevcut "7 m'de dur" yerine akıcı yavaşlama.
- Kavşak: kontrol tipine göre
  - `polis_kulesi`: polis her 8–12 sn eksen değiştirir (el işareti animasyonu), araçlar durma çizgisinde bekler.
  - `isik`: gerçek 3 renk, sarı süresi, eksenler arası **tam kırmızı** boşluğu; ana cadde koordineli ("yeşil dalga") opsiyonu 1926'dan sonra.
  - `dur/oncelik_yok`: ilk gelen geçer, sağdaki öncelikli, kavşak "rezervasyon" ile kilitlenmez (yalnız içeriye giren aracın çıkış boşluğu varsa girilir).
- Tramvay: ayrı grafik (raylar) → şeritle kesişimde öncelik.
- LOD: oyuncunun 110 m yakınında tam simülasyon, 110–400 m kaba (sadece konum+ilerleme, çarpışma yok), ötesi istatistiksel (yoğunluk).

**Oyun kancaları (zaten oyunun ruhuna uygun):** trafik kazası olayı, polis kuleleri = polis varlığı ve rüşvet noktası, çete kontrol noktası (yol kapatma), kovalamaca sırasında araçların kenara çekilmesi, bölge `kalabalik` değerine göre yoğunluk, kaldırımda satıcı/gazete çocuğu zaten var → kaldırım ağı onları da taşıyabilir.

### 3.4 Görsel sistem ("organik")

Bugünkü şerit mesh'i temel olarak iyi; eklenecekler:

1. **Spline'a geç:** polyline'ları Catmull-Rom ile yumuşat (köşeli dönüşler kalksın), yol kenarlarını bu eğriden üret.
2. **Kavşak yaması:** her kavşak için poligon: köşelerde **yuvarlak bordür yarıçapı (4–8 m)**, geçit alanı. Çizgi üst üste bindirme hilesi kalkar.
3. **Kesit:** yol tacı (ortası hafif yüksek), kenarda su kanalı/rögar ızgarası, bordür taşı, kaldırım (varsa ağaç çukuru, giriş basamağı).
4. **Kaplama splat shader'ı:** tek shader, vertex rengi + doku dizisi: asfalt / tuğla / kafa taşı / toprak karışımı, **eskime** (çatlak, yama, yağ lekesi, tramvay rayı, ıslaklık/su birikintisi, kar). Mahalle `kaplama` → doku dizisi indeksi (dönem paketinden).
5. **Prop yerleştirme kuralları (veri):** her 24–28 m'de bir lamba, kavşak köşesinde hidrant/posta kutusu/yangın alarm kutusu, her blokta çöp kutusu, yer yer bank, kavşaklarda ışık/polis kulesi, kaldırım kenarında elektrik direği (aynı hat), bina ön cephesinde tabela/direk. Mevcut `sokak_ag.json` lamba listesi bu kuralla üretilebilir.
6. **Çizgiler dönem bazlı:** 1920'de orta çizgi/şerit çizgisi yok ya da çok az (`serit_cizgisi_yil`); geçit çizgileri yalnız zamanla.
7. **Binayla uyum:** bina ön cephesi `kaldirim_ic_kenari`'na oturur (bina yerleştirme zaten yol eksenine göre `w/2+3.5` mesafede); modeller kaldırım yüksekliğine otursun.
8. Gece: gaz/elektrik lamba ışıkları (var), ıslak yolda yansıma.

---

## 4. Bunun için hazırlaman gereken modeller

### 4.1 Mevcut prop setine eklenecekler (StreetProps)
- **Trafik kulesi / polis kulübesi** (kavşak ortası, polis figürü ve el işareti için ayrı poz) — 1920'lerin en karakteristik öğesi
- **Üç renkli ışık direği** (1920'ler tipi: dört yüzlü kutu veya "kafes" lamba, direk üstü) + **sarkık/asma kavşak ışığı** (kablo)
- **El işareti levhası** ("STOP/GO" döner levha) ve polis uzun sopa/düdük
- **Dur / yön / tek yön / hız levhası** (1920 emaye stili, kare/yuvarlak)
- **Tramvay hattı direği + havai tel**, tramvay durağı levhası/sığınağı
- **At arabası bağlama halkası / su teknesi**, atlar için yem torbası
- **Telefon kulübesi, gazete otomatı, sokak saati** (var), rögar ızgarası, yağmur suyu girişi
- **Kaldırım parçaları**: düz, köşe (alçaltılmış/rampa), ağaç çukurlu, bina giriş basamaklı
- **Bordür taşı** (düz + 4–8 m yarıçaplı köşe parçaları), yol kenarı kanalı
- **Çit, parmaklık, bariyer, koni yerine tahta engel/ahşap tripod**, inşaat çit parçası
- **Ağaç** (2–3 çeşit, mevsimlik), çalı/çim kenar, sokak ağaç çukuru
- **Üst geçit/köprü** modülleri: Chicago nehri **bascule (açılır) köprü**, demiryolu üst geçidi, **yüksek hat (L) kolonları ve ray** (kent görüntüsünün ana parçası)

### 4.2 Araç seti
- Ford Model T (2–3 gövde), Model T taksi (Yellow Cab), sedan/touring otomobil (3–4), kamyon/panelvan, **polis arabası**, ambulans, **itfaiye aracı**, ekmek/süt/buz dağıtım arabası
- **At arabası** (yük arabası, binek faytonu, buz arabası), at modeli (animasyonlu yürüyüş/duruş)
- **Tramvay** (1920'ler Chicago tipi, 1 vagon + pantograf/troley direği)
- Bisiklet, el arabası, seyyar satıcı arabası, **çocuk bisikleti/yuvarlanan halka**
- (Opsiyonel) otobüs, motosiklet, çiftlik kamyonu

### 4.3 Doku / dekal seti
- Kaplama doku dizisi: asfalt, beton, tuğla, kafa taşı (granit blok), ahşap blok, toprak, ıslak varyantlar (normal map + roughness)
- Kaldırım: beton plaka, tuğla, taş plaka
- Dekal: çatlak, yama, yağ lekesi, tramvay rayı, rögar çevresi, yaprak, çamur, kar, su birikintisi
- Çizgi dekalları: orta çizgi, şerit, durma çizgisi, yaya geçidi (dönem uygun)
- Kenar eskime maskesi (yol kenarı kir/yosun)

### 4.4 Modelleme kuralları (önemli)
- Tüm prop'lar bir glb'de **adlandırılmış** (şimdi olduğu gibi `Prop_*`), pivot tabana, +Z ön
- Ölçek metre; yol/kaldırım parçaları **2 m, 4 m, 8 m modüler**; bordür köşe için 4/6/8 m yarıçap
- Araçlar: tekerlek ayrı düğüm (dönsün), ön far/stop ayrı mesh (emission), pivot arka akstan 1.5 m ilerisi
- At arabası: at ve araba ayrı düğüm (at animasyonu bağımsız)
- Her prop için isteğe bağlı `_LOD1` mesh (çok düşük poligon), >100 m'de kullanılır
- Dönem etiketi: dosya adı `Prop_...` + klasör `props/1920s/` → dönem paketi klasörü seçer

---

## 5. Uygulama sırası (öneri)

| Aşama | İş | Neden önce |
|---|---|---|
| 0 | Karar toplantısı: aşağıdaki sorular | Mimariyi şekillendirir |
| 1 | `yol_grafi.json` üretici + doğrulayıcı (kavşak/ kenar/ kapı bağlantıları), editörde görünür çizim | Her şeyin temeli |
| 2 | Yaya navigasyonu grafikten: oyuncu + yayalar kaldırım/geçit; sıkışma izleyici | Kullanıcı şikâyeti (sıkışma) hemen biter |
| 3 | Şerit grafiği + araç takip modeli + kavşak kontrol durum makinesi (dönem paketinden) | Trafik düzgün çalışır |
| 4 | Görsel: spline, kavşak yaması, bordür köşeleri, kaplama shader'ı | Modeller gelmeden prototip |
| 5 | Modelleri bağla: kule, ışık, araçlar, tramvay, proplar | Senin modellerin gelince |
| 6 | Dönem paketi: 1920 + yıla göre kademeli değişim + (test için) ikinci sahte dönem | Dönem değişimini doğrular |
| 7 | Oyun kancaları: kaza, kontrol noktası, polis kulesi=rüşvet | Oynanış |

Tahmini büyüklük: 1–3 orta, 4–6 büyük. Her aşama oynanabilir bırakılabilir (eski sistem yedekte kalır).

## 6. Kararlar (kesinleşti)
1. **Trafik kontrolü mahalleye göre:** Zaman çizelgesi yok. Bazı mahallelerde polis kulesi, bazılarında trafik ışığı olur (mahalle başına dönem paketi/ayar alanı).
2. **Yayalar:** Kaldırımdan yürür, ama yoldan da geçebilir (kısıt yok).
3. **Çarpışma yok:** Araç-yaya çarpma riski, yaralanma, çarpışma yok. Karakterler zaten ikon olarak görünür.
4. **Tramvay var:** İlk etapta dekor; istenirse gerçek ulaşım olarak genişletilebilir (grafikte hat altyapısı hazır tutulur).
5. **Yol dokusu mahalleye göre değişir** (zengin/orta/yoksul/liman vb.).
6. **Antik dönem:** Yol motoru kaldırımsız toprak yol modunu şimdiden destekler (grafikte opsiyonel alanlar).

Sonraki adım: Aşama 1 (yol grafiği üretici + doğrulayıcı).

## 7. Aşama 1 durumu (yapıldı)
- Üretici: [yol_grafi_uret.py](godot/tools/yol_grafi_uret.py) → `data/yol_grafi.json` (düğüm, kenar, kavşak kontrolü, yaklaşma açıları). `python tools/yol_grafi_uret.py --png onizleme.png` ile doğrulama raporu + önizleme.
- Mahalle ayarı (kontrol türü / kaplama / tramvay): `data/yol_mahalle.json`, elle düzenlenir.
- Sonuç: 156 çizgi → 662 düğüm, 1190 kenar; 3 bileşen (ana ağ 658 düğüm, 2 küçük kopuk parça). Bilinen uyarılar: yan yana binişik çizgilerden 99 çoklu kenar, 5 yakın düğüm çifti (Aşama 2'den önce yol_ag.json temizliği).
- Kapı bağlantıları ve yaya kenarları Aşama 2'de.

## 8. Aşama 2 durumu (yapıldı — yaya navigasyonu)
- [harita.gd](godot/scripts/core/harita.gd) `_yaya_agirlik()`: `yol_grafi.json` kenarlarından her hücre için bant çıkarılır (kaldırım 1.0, yol ortası 1.6, yol dışı 3.0). A* ızgarası bu ağırlıklarla çalışır → oyuncu, gruplar, adamlar (hepsi `yol_bul` kullanıyor) kaldırımı tercih eder, yoldan da karşıya geçebilir, bina aralarındaki dar boşluklara sapmaz.
- Doğrulama: `--yoltest` (60 rastgele bina çifti): yolun yol-dışında geçen kısmı %14.3 → %2.8 (kalan: kapıya son yaklaşma), toplam mesafe +%4, yol bulunamayan 0/60.
- Son kapı yaklaşması hâlâ 1 m ızgara (`kapi_nokta`).

## 9. Aşama 3 durumu (kısmen — kavşak kontrolü)
- [trafik.gd](godot/scripts/core/trafik.gd): her kavşak `yol_grafi.json` düğümünden kontrol türünü alır (`_kontrol_ata`). `isik` = 3 renkli ışık (eski davranış), `polis_kulesi` = ışık başlığı yok, 20 sn döngüde polis eksen çevirir (1 sn herkes bekler) + köşede lacivert kabin (geçici kutu model), `yok` = serbest geçiş. Araç ve yaya aynı `one_bak` üzerinden bu kurala uyar. Dağılım: 146 ışık, 382 polis kulesi, 6 serbest.
- Henüz yapılmadı: şerit grafiği, IDM takip modeli, kavşakta dönüş yayları (araçlar hâlâ çizgi üzerinde ilerliyor).

### Aşama 3 tamamlayıcı (yapıldı)
- [yayalar.gd](godot/scripts/core/yayalar.gd): araçlar IDM takip modeliyle (öndeki aynı şerit/yön araç + kırmızı/sarı/polis durma çizgisi) yumuşak hızlanıp yavaşlıyor; kavşakta dönüş kuadratik Bezier yayıyla yapılıyor (ters yöne dönüşte eski kayma); üst üste doğma engellendi.
- Ölçüm (40 sn simülasyon): aynı şeritteki iki aracın en yakın merkez mesafesi 0.6 m → 3.0 m. Çarpışma yok kararı gereği araçlar birbirine fizik uygulamaz.
- Ayrı "şerit grafiği" yapılmadı: araçlar zaten çizgiye şerit ofsetiyle oturuyor, takip/dönüş için gerekmedi. İleride tek yön / çok şerit gerekirse eklenir.
