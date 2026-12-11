# Kıyafet Seti — Üretim Listesi (Chicago, 1920'ler)

## 0. Üretim kuralları

**Stil:** low-poly, düz renk (texture yok), mevcut karaktere (Karakter_LowPoly) uygun. Her parça **aynı iskelete** bağlı, **A-pose**, ayrı mesh.

**Dosya içi adlandırma:** yuva öneki + kod. Örnek: `Sapka_Homburg`, `Dis_PaltoKruvaze`, `Alt_Golf`, `Ayak_Cizme`.

| Yuva | Önek | Aynı anda |
|---|---|---|
| Baş | `Sapka_` | 1 |
| Saç | `Sac_` | 1 |
| Sakal / bıyık | `Yuz_` | 1 |
| Dış giyim | `Dis_` | 1 |
| Ara kat (yelek, süveter) | `Ara_` | 1 |
| Gömlek / üst | `Ust_` | 1 |
| Boyun | `Boyun_` | 1 |
| Pantolon / etek | `Alt_` | 1 |
| Ayakkabı | `Ayak_` | 1 |
| Aksesuar | `Aks_` | 0–3 |

**Malzeme (renklendirme için şart):** her parçada `kumas` (oyun boyar), gerekiyorsa `detay` (bant, düğme, yaka; oyun koyultur) ve `sabit` (metal, deri taban). Deri `deri`, saç `sac` adında kalsın. Böylece her model, onlarca renkle çoğalır.

**Bütçe:** parça başına 100–600 üçgen. Karakter toplamı 4.000'i geçmesin (sokakta 60+ kişi var).

**Üretim promptu şablonu (İngilizce):**
> low poly 3D clothing piece, 1920s Chicago, [PARÇA TARİFİ], flat solid colors, no texture, fits A-pose male humanoid, game asset, clean topology, separate mesh, 100-600 triangles

**Öncelik:** ★ = önce üret (en çok fark yaratır).

**Mahalle kısaltmaları:** HT Hilltop · DT Downtown · GC Gold Coast · SS Southside · ES Eastside · FL Flats · DK Docks · LI Little Italy · SY Stockyards · CT Chinatown · PL Pilsen · BP Bridgeport · TÜM hepsi

---

## 1. Gövde tabanları (çeşitliliği en çok bunlar artırır)

| Kod | Tarif |
|---|---|
| ★ Erkek_Normal | mevcut |
| ★ Kadin_Normal | ince omuz, belirgin bel; şu an oyunda hiç kadın yok |
| ★ Erkek_Iri | geniş omuz, kalın kol (liman, mezbaha) |
| ★ Erkek_Gobekli | göbekli patron, esnaf |
| Erkek_Zayif | uzun, çelimsiz |
| Erkek_Yasli | hafif kambur |
| Kadin_Dolgun | geniş kalça |
| Kadin_Yasli | kambur, kısa |
| ★ Cocuk_Erkek | 8–12 yaş |
| Cocuk_Kiz | 8–12 yaş |
| Genc_Erkek | 14–17 yaş, uzun bacak |

## 2. Erkek — baş

| Kod | Tarif | Mahalle |
|---|---|---|
| ★ Sapka_Fotr | mevcut fötr | TÜM |
| Sapka_FotrGenis | geniş kenarlı, öne eğik (gangster) | DT LI |
| Sapka_FotrDar | dar kenarlı, memur | DT |
| ★ Sapka_Homburg | kıvrık kenarlı, sert, çukur tepe | GC HT |
| ★ Sapka_Melon | yuvarlak sert melon | DT BP ES |
| ★ Sapka_Silindir | yüksek silindir | GC |
| Sapka_Panama | açık hasır, yaz | GC HT LI |
| Sapka_Kanotye | düz tepeli hasır, kurdeleli | DT HT |
| ★ Sapka_Kasket | mevcut | TÜM |
| ★ Sapka_Newsboy | kabarık sekiz dilim, düğmeli | ES FL PL |
| Sapka_KasketYatik | yana yatık İrlanda kasketi | ES BP |
| Sapka_Coppola | yassı İtalyan kasketi | LI |
| ★ Sapka_Bere | yün örgü bere | DK SY |
| Sapka_BerePonpon | kıvrık kenarlı ponponlu | DK FL |
| Sapka_Denizci | siperli kaptan kasketi, kordonlu | DK |
| Sapka_MusambaBalikci | geniş arka kenarlı sarı yağmurluk şapkası | DK |
| Sapka_Isci | kısa siperli demiryolcu kepi, çizgili | BP |
| Sapka_DeriKep | sert siperli deri kep | FL SY |
| Sapka_Mezbaha | beyaz bez takke | SY |
| Sapka_Asci | uzun aşçı kepi | TÜM |
| Sapka_Kulaklik | kulaklıklı kürklü kış şapkası | PL SY DK |
| Sapka_Astragan | kalpak, kıvırcık kürk | PL |
| Sapka_Cin | düğmeli yuvarlak takke | CT |
| Sapka_HasirKonik | geniş hasır şapka | CT |
| Sapka_Polis | sekiz köşeli polis kepi, yıldızlı | TÜM |
| Sapka_PolisMiğfer | yuvarlak yüksek devriye başlığı | DT |
| Sapka_Itfaiye | arkası uzun miğfer | TÜM |
| Sapka_Postaci | düz tepeli posta kepi | TÜM |
| Sapka_Bellboy | yuvarlak kutu kep, şeritli | DT GC |
| Sapka_Sofor | siperli şoför kepi | GC HT |
| Sapka_Beysbol | kısa siperli takım kepi | SS ES |
| Sapka_Muhasebeci | yeşil güneş siperliği, bantlı | DT |

## 3. Erkek — dış giyim

| Kod | Tarif | Mahalle |
|---|---|---|
| ★ Dis_CeketTek | tek sıra düğme (mevcut ceket) | TÜM |
| ★ Dis_CeketKruvaze | çift sıra, sivri yaka | DT LI GC |
| Dis_CeketBolKesim | omzu geniş, uzun etekli | SS LI |
| Dis_CeketDar | yüksek düğmeli dar kesim | DT HT |
| Dis_CeketTuvit | kalın tüvit, deri dirsek yaması | HT BP |
| ★ Dis_CeketIsci | cepli kaba keten iş ceketi | FL SY BP |
| Dis_CeketYamali | yamalı, eprimiş | FL ES |
| Dis_CeketNorfolk | kemerli, pileli av ceketi | HT |
| Dis_Smokin | saten yakalı | GC |
| Dis_Frak | kuyruklu | GC |
| Dis_Jaket | uzun arkalı sabah ceketi | GC HT |
| Dis_CeketKeten | açık renk yazlık | GC SS |
| Dis_Blazer | çizgili kulüp ceketi, armalı | HT GC |
| ★ Dis_PaltoUzun | diz altı yün palto | TÜM |
| ★ Dis_PaltoKruvaze | çift sıra kalın palto | DT BP |
| Dis_PaltoKurkYaka | kürk yakalı | GC |
| Dis_PaltoPelerinli | omuz pelerinli | HT |
| Dis_Chesterfield | kadife yakalı ince palto | DT HT |
| ★ Dis_Trench | kemerli apoletli yağmurluk | DT SS |
| Dis_Musamba | uzun sarı/siyah muşamba | DK |
| ★ Dis_Peacoat | kısa lacivert denizci montu | DK |
| Dis_Mackinaw | kareli kalın oduncu montu | SY DK |
| Dis_DeriMont | kısa deri mont | FL SS |
| Dis_Gocuk | kürk astarlı kaba kaban | PL SY |
| Dis_AskerKaputu | savaştan kalma kaput | FL ES |
| Dis_HirkaKalin | şal yakalı örgü hırka | LI PL |
| ★ Dis_Changshan | yandan düğmeli uzun Çin cübbesi | CT |
| ★ Dis_Magua | kısa dik yakalı Çin ceketi, kurbağa ilik | CT |
| Dis_CinPamuklu | kapitone kışlık ceket | CT |
| Dis_PolisCeketi | pirinç düğmeli, kemerli | TÜM |
| Dis_PolisPaltosu | uzun lacivert | TÜM |
| Dis_BeyazOnluk | doktor, eczacı | TÜM |
| Dis_GarsonCeketi | kısa beyaz | DT GC |
| Dis_BellboyCeketi | çok düğmeli kırmızı | DT GC |
| Dis_DinAdami | uzun siyah cüppe | LI ES PL |

## 4. Erkek — ara kat

| Kod | Tarif | Mahalle |
|---|---|---|
| ★ Ara_Yelek | mevcut | TÜM |
| Ara_YelekKruvaze | çift sıra | GC DT |
| Ara_YelekYaka | yakalı, köstek cepli | HT |
| Ara_YelekDeri | kalın deri iş yeleği | SY BP |
| Ara_YelekOrgu | düğmeli yün yelek | LI PL |
| Ara_YelekIslemeli | işlemeli Slav yeleği | PL |
| Ara_Suveter | V yaka | HT SS |
| ★ Ara_BalikciKazak | boğazlı kalın örgü | DK |
| Ara_KazakDesenli | baklava desenli | HT GC |
| Ara_KazakAran | burgulu İrlanda örgüsü | ES BP |
| ★ Ara_Askilar | pantolon askısı (yeleksiz görünüm) | FL SY ES LI |
| ★ Ara_OnlukDeri | kasap/demirci önlüğü | SY FL |
| Ara_OnlukBeyaz | bakkal, berber, fırıncı | TÜM |
| Ara_OnlukBel | garson bel önlüğü | LI CT DT |
| Ara_Tulum | askılı işçi tulumu | FL BP |
| Ara_Kusak | geniş bel kuşağı | CT LI |

## 5. Erkek — gömlek

| Kod | Tarif | Mahalle |
|---|---|---|
| ★ Ust_Gomlek | mevcut | TÜM |
| Ust_YakaDik | ayrı sert dik yaka | GC HT |
| Ust_YakaKulup | yuvarlak uçlu yaka, iğneli | DT |
| Ust_Yakasiz | yakasız işçi gömleği (grandad) | ES BP LI |
| ★ Ust_KolSivali | dirseğe sıvalı | FL SY DK |
| Ust_KolBantli | kol lastikli | DT |
| Ust_IsGomlegi | kalın, iki cepli | FL BP |
| Ust_Fanila | düğmeli uzun kollu içlik | FL SY |
| Ust_Atlet | askılı atlet | DK SY |
| Ust_CizgiliDenizci | enine çizgili | DK |
| Ust_Oduncu | kareli flanel | SY DK |
| Ust_Beysbol | takım forması | SS |
| Ust_CinGomlek | dik yaka, düz kapama | CT |
| Ust_Islemeli | işlemeli yakalı | PL |
| Ust_Yirtik | yırtık, yamalı | FL |

## 6. Erkek — boyun

| Kod | Tarif | Mahalle |
|---|---|---|
| ★ Boyun_Kravat | düz kravat | DT GC LI |
| Boyun_KravatCizgili | verev çizgili | DT HT |
| Boyun_KravatOrgu | düz uçlu örgü | SS |
| ★ Boyun_Papyon | papyon | GC DT |
| Boyun_Ascot | geniş ipek ascot, iğneli | HT |
| Boyun_Plastron | frak plastronu | GC |
| ★ Boyun_Atki | yün atkı | TÜM |
| Boyun_AtkiIpek | beyaz ipek atkı | GC |
| ★ Boyun_Mendil | bağlı fular | FL SY ES LI |
| Boyun_Bandana | yüze çekilebilen | FL DK |
| Boyun_Hac | zincirli haç | LI ES |

## 7. Erkek — pantolon

| Kod | Tarif | Mahalle |
|---|---|---|
| ★ Alt_Pantolon | mevcut | TÜM |
| Alt_Ütülü | ütü çizgili, duble paça | DT GC |
| ★ Alt_BolPaca | geniş "Oxford bags" | GC SS |
| ★ Alt_Golf | dizde büzgülü (knickerbocker) + uzun çorap | HT ES |
| Alt_Isci | geniş kaba pantolon | FL SY |
| Alt_Yamali | diz yamalı | FL ES |
| Alt_PacaKivrik | kıvrık paça, bot üstü | DK BP |
| Alt_Denizci | önden düğmeli bol | DK |
| Alt_Binici | kalçası geniş binici pantolonu | HT |
| Alt_Tulum | tam tulum | BP FL |
| Alt_CinSalvar | bol, bilekten bağlı | CT |
| Alt_Polis | yan şeritli | TÜM |
| Alt_Kisa | askılı kısa pantolon (çocuk) | TÜM |

## 8. Erkek — ayakkabı

| Kod | Tarif | Mahalle |
|---|---|---|
| ★ Ayak_Iskarpin | mevcut | TÜM |
| ★ Ayak_IkiRenk | beyaz-kahve/siyah (spectator) | GC LI SS |
| Ayak_Rugan | parlak ince | GC |
| Ayak_Getr | düğmeli tozluklu (spats) | GC DT LI |
| Ayak_Brogue | delik işlemeli | DT HT |
| Ayak_BotBagli | bilek boy bağcıklı | TÜM |
| ★ Ayak_IsBotu | kalın tabanlı iş botu | FL SY BP |
| Ayak_CizmeLastik | diz altı lastik çizme | DK SY |
| Ayak_CizmeDeri | uzun deri çizme | HT PL |
| Ayak_Yirtik | burnu açılmış | FL |
| Ayak_CinPabuc | kumaş pabuç, beyaz taban | CT |
| Ayak_Kece | keçe kış botu | PL |

## 9. Saç, bıyık, sakal

| Kod | Tarif |
|---|---|
| ★ Sac_Kisa | mevcut |
| ★ Sac_GeriTaranmis | briyantinli |
| Sac_YandanAyrik | keskin ayrık |
| Sac_OrtadanAyrik | iki yana yapışık |
| Sac_Alabros | çok kısa |
| Sac_Kivircik | kısa kıvırcık |
| Sac_Daginik | taranmamış |
| Sac_Kel | tam kel |
| Sac_YanKel | tepesi açık |
| Sac_Orgu | uzun tek örgü (yaşlı Çinli) |
| Yuz_BiyikIngiliz | kısa fırça |
| ★ Yuz_BiyikPalabiyik | kalın sarkık |
| Yuz_BiyikKalem | ince çizgi |
| Yuz_BiyikBurma | uçları kıvrık |
| Yuz_BiyikIncin | uzun ince sarkık |
| ★ Yuz_Kirli | kirli sakal |
| Yuz_SakalKisa | düzgün kısa |
| Yuz_SakalUzun | uzun, kır |
| Yuz_Keci | keçi sakal |
| Yuz_Favori | uzun favoriler |
| Yuz_Yara | yanak yarası |

## 10. Kadın

### Baş ve saç
| Kod | Tarif | Mahalle |
|---|---|---|
| ★ Sapka_Cloche | kulaklara inen çan şapka | TÜM |
| Sapka_ClocheCicek | yandan çiçekli | HT LI |
| Sapka_ClocheKurdele | geniş kurdeleli | DT |
| Sapka_GenisKenar | büyük kenarlı, tüylü | GC HT |
| Sapka_Turban | broşlu türban | GC |
| Sapka_BantTuylu | tüylü saç bandı (flapper) | GC |
| Sapka_BereKadin | yana yatık bere | PL DT |
| ★ Sapka_Basortu | çene altından bağlı | PL LI SY |
| Sapka_SalOmuz | başa alınan şal | LI ES |
| Sapka_Hemsire | beyaz kep | TÜM |
| Sapka_Hizmetci | dantel kep | GC HT |
| ★ Sac_Bob | düz küt kesim | GC DT |
| Sac_Dalgali | parmak dalgası | GC SS |
| ★ Sac_Topuz | ense topuzu | TÜM |
| Sac_TopuzYuksek | kabarık eski moda | HT |
| Sac_Orguler | iki örgü | PL CT |
| Sac_CinTopuz | iğneli sıkı topuz | CT |
| Sac_Uzun | salık | FL |

### Elbise, üst, etek
| Kod | Tarif | Mahalle |
|---|---|---|
| ★ Dis_ElbiseDusukBel | düz, düşük belli, diz altı | DT SS |
| Dis_ElbiseFlapper | püsküllü, askılı | GC |
| Dis_ElbiseBoncuk | boncuklu gece elbisesi | GC |
| Dis_ElbiseGunduz | beyaz yakalı sade | HT DT |
| ★ Dis_ElbiseBasma | küçük desenli ev elbisesi | SY PL ES BP |
| Dis_ElbiseUzun | bileğe kadar eski moda | LI PL |
| Dis_ElbiseYas | tam siyah | LI ES |
| ★ Dis_Qipao | dik yakalı yandan yırtmaçlı | CT |
| Dis_CinUstluk | bol kollu ceket | CT |
| ★ Dis_MantoDuz | düz kesim manto | TÜM |
| Dis_MantoKurk | kürk manto | GC |
| Dis_Etol | omuzda tilki kürkü | GC HT |
| Dis_Pelerin | kısa pelerin | HT |
| Dis_CeketTayyor | tayyör ceketi | DT |
| ★ Dis_Sal | omuz şalı | LI PL SY ES |
| Dis_Hirka | uzun örgü hırka | TÜM |
| Ust_Bluz | düğmeli yüksek yaka | TÜM |
| Ust_BluzDenizci | geniş denizci yaka | DT |
| ★ Alt_EtekPileli | pileli diz altı | DT HT |
| Alt_EtekDuz | dar düz | DT |
| Alt_EtekUzun | uzun yün | PL LI SY |
| Alt_EtekYamali | yamalı | FL |
| Ara_OnlukKadin | önden göğüslüklü | PL SY LI |
| Ara_OnlukHizmetci | fırfırlı beyaz | GC HT |
| Ara_Hemsire | beyaz önlüklü forma | TÜM |

### Ayakkabı ve aksesuar
| Kod | Tarif | Mahalle |
|---|---|---|
| ★ Ayak_MaryJane | bantlı alçak topuk | TÜM |
| Ayak_TBant | T bantlı dans ayakkabısı | GC |
| Ayak_KadinBot | bağcıklı yüksek bot | SY PL FL |
| Ayak_Terlik | ev terliği | LI FL |
| Aks_Inci | uzun inci kolye | GC HT |
| Aks_Boa | tüy boa | GC |
| Aks_CantaEl | küçük el çantası | DT GC |
| Aks_Sepet | pazar sepeti | LI PL SY |
| Aks_Semsiye | dantel güneş şemsiyesi | HT |
| Aks_Eldiven | uzun/kısa eldiven | GC HT |
| Aks_Bebek | kucakta kundak | TÜM |
| Aks_Agizlik | uzun sigara ağızlığı | GC |

## 11. Ortak aksesuarlar

| Kod | Tarif | Mahalle |
|---|---|---|
| ★ Aks_Gozluk | yuvarlak çerçeve | TÜM |
| Aks_Monokl | tek cam, ipli | GC |
| Aks_Kostek | yelekte zincirli saat | HT DT GC |
| Aks_CepMendili | göğüs mendili | GC LI |
| Aks_Karanfil | yaka çiçeği | LI GC |
| ★ Aks_Puro | ağızda puro | LI GC DT |
| ★ Aks_Sigara | ağızda sigara | TÜM |
| Aks_Pipo | pipo | DK HT BP |
| Aks_CinPipo | uzun saplı ince pipo | CT |
| Aks_KurdanKibrit | ağızda kibrit çöpü | ES LI |
| ★ Aks_Baston | topuzlu baston | HT GC |
| Aks_Semsiye | siyah kapalı şemsiye | DT |
| ★ Aks_EvrakCantasi | deri çanta | DT |
| Aks_Bavul | eski bavul (yeni göçmen) | PL CT LI |
| Aks_Gazete | koltuk altında gazete | DT |
| Aks_GazeteCantasi | omuzdan gazete torbası | TÜM |
| Aks_Cuval | sırtta çuval | DK FL |
| Aks_Sandik | omuzda sandık | DK |
| Aks_Kanca | yükçü kancası | DK |
| Aks_Halat | omuzda halat | DK |
| Aks_Satir | kemerde satır | SY |
| Aks_Kurek | omuzda kürek | FL BP |
| Aks_AletCantasi | tamirci çantası | BP FL |
| Aks_Sefertasi | teneke yemek kabı | BP FL SY |
| Aks_SirikSepet | omuz sırığı, iki sepet | CT |
| Aks_SeyyarTabla | boyundan askılı tabla | LI CT |
| Aks_BoyaKutusu | ayakkabı boyacısı kutusu | DT |
| Aks_Akordeon | akordeon | LI PL |
| Aks_Trompet | trompet kutusu | SS GC |
| Aks_KemanKutusu | keman kutusu | LI DT |
| Aks_Sise | cepte yassı şişe | FL ES DK |
| Aks_Cop | polis copu | TÜM |
| Aks_Rozet | yelekte yıldız rozet | TÜM |
| Aks_Kolluk | sendika/parti pazubendi | BP SY |
| Aks_GozBandi | tek göz bandı | DK |
| Aks_Koltuk | koltuk değneği (gazi) | FL ES |
| Aks_Eldiven_Is | kalın iş eldiveni | SY BP DK |

## 12. Kumaş / desen varyasyonları

Aynı modelden ayrı sürümler (kumaşta ince geometri veya köşe rengiyle):
`_Cizgili` (ince tebeşir çizgisi, DT LI) · `_KalinCizgi` (SS GC) · `_Kareli` (HT SY) · `_Ekose` (ES BP) · `_Baliksirti` (HT DT) · `_Yamali` (FL) · `_Kirli` (SY FL) · `_Kanli` (yalnız SY önlük) · `_Puantiye` (kadın) · `_Cicekli` (kadın PL SY) · `_Ejder` (CT) · `_Islemeli` (PL CT)

---

## 13. Mahalle kimlikleri, renk paletleri, hazır kombinler

### HT — Hilltop (eski para, sakin)
Renkler: `2f3550 5b4a63 b5a98c 3d4a45 6e2f38`
1. Tüvit ceket + golf pantolon + kasket + brogue
2. Chesterfield + homburg + baston + eldiven
3. Blazer + keten pantolon + kanotye
4. Baklava kazak + golf pantolon + pipo
5. Pelerinli palto + homburg + köstek
6. Norfolk + binici pantolonu + deri çizme
7. K: gündüz elbisesi + çiçekli cloche + inci
8. K: pelerin + pileli etek + güneş şemsiyesi
9. Hizmetçi: siyah elbise + fırfırlı önlük + dantel kep
10. Şoför: düğmeli ceket + şoför kepi + deri çizme

### DT — Downtown (memur, banker, kalabalık)
Renkler: `22242c 34363f 4a4036 1f2b3a 5a5c66`
1. Kruvaze takım + fötr + kravat + evrak çantası
2. Gri takım + melon + getr + gazete
3. Yelekli, ceketsiz + kol bandı + yeşil siperlik (muhasebeci)
4. Trench + dar fötr + sigara
5. Tek sıra takım + papyon + gözlük
6. K: tayyör + düz etek + cloche
7. K: düşük belli elbise + el çantası + MaryJane
8. Bellboy: kırmızı ceket + kutu kep
9. Boyacı çocuk: sıvalı gömlek + newsboy + boya kutusu
10. Borsacı: çizgili kruvaze + puro + köstek

### GC — Gold Coast (yeni para, caz)
Renkler: `e6dcc4 b9a77c 6b2f45 2f4a5a 1d1d22`
1. Smokin + papyon + rugan
2. Frak + silindir + beyaz atkı
3. Krem keten takım + panama + iki renk ayakkabı
4. Kürk yakalı palto + homburg + baston
5. Çizgili blazer + bol paça + kanotye
6. K: püsküllü elbise + tüylü bant + inci
7. K: boncuklu elbise + boa + ağızlık
8. K: kürk manto + türban + eldiven
9. Garson: beyaz ceket + papyon + bel önlüğü
10. Caz müzisyeni: yelek + sıvalı gömlek + trompet kutusu

### SS — Southside (sıcak, kalabalık işçi mahallesi)
Renkler: `8a6a50 7a5a68 5a7aa0 b04a40 c8b48a`
1. Bol kesim ceket + geniş fötr + iki renk ayakkabı
2. Süveter + bol paça + newsboy
3. Yelek + sıvalı gömlek + askı
4. Beysbol forması + takım kepi
5. Deri mont + kasket
6. Trench + fötr + örgü kravat
7. K: düşük belli elbise + parmak dalgası
8. K: hırka + uzun etek + sepet
9. Müzisyen: bol takım + trompet
10. Berber: beyaz önlük + papyon

### ES — Eastside (İrlandalı, bıçkın)
Renkler: `55705a 7a6248 44444e 6a4630 33402e`
1. Yatık kasket + yelek + yakasız gömlek
2. Aran kazak + bol pantolon + iş botu
3. Newsboy + askı + sıvalı gömlek
4. Eski asker kaputu + bere
5. Melon + kruvaze ceket (mahalle reisi)
6. Yamalı ceket + golf pantolon (genç)
7. K: basma elbise + şal
8. K: yas elbisesi + başa şal
9. Rahip: siyah cüppe
10. Meyhaneci: bel önlüğü + kol bandı + palabıyık

### FL — Flats (yoksul sanayi)
Renkler: `5e5448 6c6258 4a5260 7a5a40 3c3c40`
1. Yamalı ceket + yırtık ayakkabı + kasket
2. Tulum + iş botu + deri kep
3. Fanila + askı + kirli sakal
4. Eski kaput + bere + koltuk değneği
5. Atlet + işçi pantolonu + mendil
6. Deri önlük + sıvalı gömlek + kürek
7. K: yamalı etek + salık saç + şal
8. K: basma elbise + yüksek bot
9. Çocuk: bol ceket + büyük kasket + çıplak ayak
10. Hurdacı: katmanlı yırtık giysi + çuval

### DK — Docks (liman)
Renkler: `3f5262 5a4a38 6e6a5a 2c3440 8a5a30`
1. Peacoat + yün bere + pipo
2. Balıkçı kazağı + lastik çizme
3. Atlet + denizci pantolonu + kanca
4. Sarı muşamba + muşamba şapka
5. Kaptan kasketi + kruvaze lacivert
6. Mackinaw + bere + halat
7. Çizgili tişört + bandana
8. Deri yelek + sandık
9. K: şal + uzun etek + balık sepeti
10. Gümrükçü: üniforma ceketi + kep

### LI — Little Italy
Renkler: `7a2e2e 3d5a3a 2b2b30 b89c6c 5a3a52`
1. Çizgili kruvaze + geniş fötr + getr + puro
2. Coppola + yelek + yakasız gömlek
3. Sıvalı gömlek + askı + palabıyık
4. Örgü hırka + coppola (dede)
5. Beyaz önlük + sıvalı kol (fırıncı)
6. Keten takım + panama + karanfil
7. K: siyah uzun elbise + başörtü (nonna)
8. K: basma elbise + önlük + sepet
9. Seyyar satıcı: yelek + tabla + kasket
10. Akordeoncu: yelek + mendil + coppola

### SY — Stockyards (mezbaha)
Renkler: `5a4438 6a5a4a 48403a 7a3a30 55524a`
1. Deri önlük + lastik çizme + takke
2. Kanlı beyaz önlük + satır
3. Oduncu gömleği + askı + bere
4. Gocuk + kulaklıklı şapka
5. Sıvalı gömlek + iş eldiveni + kasket
6. Mackinaw + iş botu + sefertası
7. K: başörtü + basma elbise + önlük
8. K: şal + uzun etek + yüksek bot
9. Kantar memuru: yelek + siperlik + gözlük
10. Hayvan güdücü: uzun palto + çizme + değnek

### CT — Chinatown
Renkler: `8a2a28 26364a 1c1c22 6a5a30 3a5a50`
1. Changshan + takke + kumaş pabuç
2. Magua + bol pantolon
3. Batı tarzı takım + fötr (tüccar)
4. Pamuklu ceket + bağlı paça
5. Dik yaka gömlek + bel önlüğü (aşçı)
6. Hasır şapka + sırık-sepet
7. Yaşlı: uzun cübbe + uzun sakal + ince pipo
8. K: qipao + iğneli topuz
9. K: bol ceket + pantolon + örgü
10. Çamaşırcı: sıvalı gömlek + önlük + bohça

### PL — Pilsen (Slav göçmen)
Renkler: `6a4a6a 4a6a8a 9a6a3a 5a6a4a 7a3a3a`
1. İşlemeli yelek + kasket + bol pantolon
2. Gocuk + astragan kalpak
3. Örgü yelek + palabıyık + pipo
4. Yeni göçmen: eski takım + bavul
5. Fırıncı: beyaz önlük + takke
6. İşlemeli gömlek + kuşak + çizme
7. K: çiçekli başörtü + uzun etek + önlük
8. K: şal + basma elbise + sepet
9. Akordeoncu: yelek + kasket
10. Terzi: yelek + gözlük + boyunda mezura

### BP — Bridgeport (demiryolu, sendika)
Renkler: `2f3d4f 55483a 3e4a3e 6a6a70 4a3030`
1. Çizgili tulum + demiryolcu kepi + mendil
2. İş ceketi + kasket + sefertası
3. Deri yelek + sıvalı gömlek + eldiven
4. Kruvaze palto + melon (sendika başkanı)
5. Aran kazak + yatık kasket
6. Tüvit ceket + pipo
7. K: basma elbise + hırka
8. K: manto + cloche (sade)
9. Makinist: tulum + gözlük + alet çantası
10. Grevci: iş ceketi + pazubent + gazete

---

## 14. Meslek üniformaları

Polis (yaz/kış), dedektif (trench + fötr), federal ajan (koyu takım + dar fötr), itfaiyeci, postacı, doktor, hemşire, rahip, rahibe, kasap, fırıncı, berber, garson, barmen, bellboy, kapıcı (uzun apoletli palto), şoför, kondüktör, pilot (deri mont + gözlük), tamirci, kömürcü (isli), sütçü (beyaz takım + kep), buzcu (deri omuzluk), gazeteci çocuk, fotoğrafçı, avukat, kumarbaz (yelek + kol bandı + yeşil siperlik), bahisçi (kareli takım + melon), mahkûm (çizgili), gazi asker.

## 15. Mevsim

| Mevsim | Eklenir | Kalkar |
|---|---|---|
| Kış | palto, atkı, eldiven, kulaklıklı şapka, kürk | keten, hasır |
| İlkbahar / güz | trench, süveter, yelek | kürk |
| Yaz | keten, panama, kanotye, sıvalı kol, atlet | palto, atkı |

## 16. Üretim sırası

1. Kadın ve çocuk gövdesi + Sac_Bob, Sac_Topuz, Cloche, basma elbise, manto, MaryJane
2. ★ erkek parçaları (şapkalar, paltolar, işçi giysileri, Çin takımları)
3. Mahalle imza aksesuarları
4. Kalanlar ve desen sürümleri
