# Kara Kalem — Oynanış ve Mekanikler Rehberi

1920'ler Chicago'sunda geçen suç ve hayat simülasyonu. Bu belge oyundaki bütün sistemleri, kuralları ve rakamlarını anlatır. Rakamlar koddan alınmıştır (`godot/scripts/core/`); denge ayarı yapıldıkça değişebilir. Tasarım niyeti için [GDD.md](GDD.md), [TASARIM_YON.md](TASARIM_YON.md), [AILE_SISTEMI.md](AILE_SISTEMI.md); süreli işler için [FIRSATLAR.md](FIRSATLAR.md) ayrıca okunabilir.

---

## 1. Oyunun fikri

Oyun, bir adamın (ya da ailenin) şehirde ne olacağına **senin** karar verdiğin açık uçlu bir hayat simülasyonudur. Sabit bir hikâye yok; herkes aynı yerden, **havaalanından** başlar. Elinde dedenden kalan bir daire ve birkaç yüz dolar vardır. Üç ana yol:

- **Dürüst tüccar:** dükkân al, işlet, mafyaya bulaşma.
- **Mahalle adamı / haraççı:** ekip kur, esnaftan haraç al, mahalle fethet.
- **Don:** şehrin çoğuna hâkim ol, rakip aileleri yen ya da onlarla ittifak kur.

Oyun yalnızca **ölümle** biter, o da mirasçı seçilmezse. Mirasçı varsa aile devam eder (nesil sistemi). Büyük dönüm noktaları "kazanım" olarak kaydedilir; oyunun bir "bitiş ekranı" yoktur, üç **zafer yolu** (§17) vardır.

## 2. Kontroller

| Girdi | İş |
|---|---|
| Sol tık | Yürü / binaya gir |
| Sağ tık | Bilgi |
| WASD | Hareket |
| Boşluk | Duraklat |
| 1 / 2 / 3 | Hız |
| T | Adamlar paneli |
| F | Defter (Kara Defter) |
| B | Mahalleler |
| H | Eve git |
| V | Sis |
| O | Süreli işe git |
| J | İşe git |
| G | Silahlar |
| Y | Beceriler |
| K | Aile |
| P | Durum |
| C | Kamerayı karaktere döndür |
| Enter | Hile kutusu |
| Esc | Kapat / duraklat menüsü |
| F6 / F9 | Kaydet / yükle |
| F11 | Tam ekran |

Binaların içine girince zaman durur. Zaman durduğunda da binalara tıklanabilir, üzerine gelince isim çıkar.

## 3. Zaman

- Hız ×1'de **1 gerçek saniye = 8 oyun dakikası**. 1 gün = 1440 dk, 1 ay = **10 gün**, 1 yıl = 12 ay.
- Günlük döngü (`_gun`): olaylar, gazete, meslek, polis, sabıka, yol, işler, kara para, ilgi/talepler, beceri, ün, kişiler, koz, kazanım, nüfuz, silah. Sonra her iş yeri için haftalık gelirin 1/7'si işlenir.
- Aylık döngü (`_ay`): kira, işler, aklama, nüfuz, kötü yol, salgın, polis, borç, gerginlik, rakip aileler, koz, miras, ilan. Ardından haraç gelirleri, adam maaşları, mahalle huzuru/ilerlemesi ve rakiplerin fethi.
- Mevsim önemlidir: kışın salgın ihtimali yükselir (§8).

## 4. Dünya: 12 mahalle

Hilltop, Downtown, Southside, Eastside, Flats, Docks, Gold Coast, Little Italy, Stockyards, Chinatown, Pilsen, Bridgeport.

Her mahallenin: komşuları (fetih yalnızca komşudan yayılır), **karakteri** (şiddet/korku çarpanları), başlangıç **nüfuzları** (aile başına), **servet** (★1–5), **ilerleme**, **huzur**, **tanınırlık**, **şiddet** ve **korku** değerleri vardır.

- **Hâkim:** nüfuzu en yüksek ve en az **35** olan taraf. Hâkim değişince haber düşer.
- **Huzur** (hedef): 65 + (şiddet−40)/8 + 4×garnizon − rakip baskısı − haraç cezası. Düşük huzur mahalle gelişimini (ilerleme) durdurur; <30 iken ilerleme düşer.
- **Servet ★** ilerleme dolunca artar; gelir çarpanını büyütür.
- Oyuncunun ayak basamadığı mahallede iş yapılamaz: **önce komşu bir mahalleye hâkim olmak** gerekir (erişim kuralı).
- **Garnizon:** mahalleye adam koyarsan huzuru ve savunmayı artırır; kişi başı aylık $40 maaş.

**Ele geçirme:** erişebildiğin mahalle; kendi mahallen, nüfuzunun en az 15 olduğu ya da komşusuna hâkim olduğun mahalledir. Nüfuz; dükkân alma (+4), haraca bağlama (+3), kiralama/devralma (+2), dostluk (+2) ve mahalle işleriyle (§11, `B` paneli) birikir. Bir mahalleyi aldığında kısa bir sinematik oynar.

### Aileler

6 NPC ailesi + oyuncu. Rütbeler: **don > ikinci > danışman > kaptan > asker**; her ailenin kendi rütbe adları ve isimli kadrosu vardır. Her ailenin karakteri (saldırganlık, kültür) farklıdır.

**Aile ekonomisi (aylık):** her ailenin $100 sokak geliri vardır. En zengin 3 mahallesi tam gelir verir (servet × $90), fazlası %40 verir ve her biri $60 yönetim gideri çıkarır; adam başı gider $12. Kasanın $2000 üstünün %35'i her ay harcanır; borcun %20'si silinir. Böylece büyük aile sınırsız zenginleşmez, mahallesini kaybeden de toparlanabilir.

## 5. Başlangıç: karakter ve aile

Menüde: **ad, yaş, köken, geçmiş, aile adı**.

- **Yaş:** <25 güç+1/karizma−1; 40+ güç−1/karizma+1/zeka+1; 55+ güç−2/karizma+1/zeka+1.
- **Statlar:** güç, nişan, zeka, karizma (1–10; taban 5). HP = 100 + (güç−5)×6; isabet = 0,5 + (nişan−5)×0,04; ücret çarpanı zekâ ve karizmaya bağlı.
- **Köken:** havaalanından gelen ($350 temiz, dedenin dairesi), Southside'lı ($1500 ama babanın borcu), bir ailenin adamı ($600 temiz + $500 kirli, aylık $80 pay), dışarıdan gelen ($45, kiralık oda $12/ay).
- **Geçmiş:** liman işçisi, eski boksör, savaş gazisi, muhasebeci, kaçakçı çırağı: stat kaydırır, bazılarına para verir.
- **Aile adı:** istersen yazarsın; boş bırakırsan soyadından türer ("Romano Ailesi"). Haritada, defterde ve ekip panelinde bu ad geçer.

## 6. Para: temiz ve kirli

İki ayrı kasa:

- **Temiz:** meşru gelir, dükkân satın alma, yatırım, hediye, vergi.
- **Kirli:** haraç, bodrum içkisi, soygun, kirli işler. Adam maaşı, ittifak, himaye, rüşvet kirliden ödenir.

Kirliyi temize çevirmenin tek yolu **aklamadır** (§12). Polis ve federaller kirli paraya bakar.

## 7. İşletmeler

| Tür | Haftalık gelir | Direnç | Fiyat |
|---|---|---|---|
| Esnaf | 14 | 3 | $700 |
| Eğlence | 28 | 5 | $1500 |
| Lüks | 42 | 6 | $2400 |
| Atölye | 22 | 5 | $1100 |
| Depo | 32 | 6 | $1700 |
| Konut | 11 | 2 | $500 |
| Resmî | (satılmaz) | | |

Her iş yerinin durumu: **kendin ona sahipsin**, **haraç bağlısı**, **rakibin haracında**, **boş (ilanda)** ya da bağımsız. Esnaf kapanabilir; ilan çıkar, kiralanır ya da satılır (aylık %3 kapanma, %7 kiracı bulma).

### 7.1 Sahip olma (tüccar yolu)
- **Satın al** (temiz). Lüks ve resmî yerler için sicilin temiz ya da yasal itibarın ≥20 olmalı.
- Haftalık meşru gelir günlük 1/7 olarak akar; **işletme geliştirme** (`isletme.gd`) ve yol/aile çarpanları uygulanır.
- Çalışma: sahip olmadığın yerde 8 saatlik **mesai** ($ücret = (4 + gelir×0,25) × çarpan).
- **İş başvurusu** haritada ikonla görünür, `J` ile işe gidersin.

### 7.2 Haraç (mafya yolu)
Adam gönder (`haraclan`), başarırsa yer **haraçlı** olur ve biriken para ayda ödenir.

- Haraç seviyeleri: **Yok, %8, %15, %25** (mahalle ayarı). Yüksek haraç gelir verir ama şiddeti artırır, huzuru ve ilerlemeyi düşürür.
- **Başarı şansı** = 0,38 + (beceri − direnç)/60 + 0,15×korku + 0,1×şiddet… (sıkı sınırlarla).
- Başarısızlıkta %35 ihtimalle adam **3 gün hapse** girer.
- **Direniş:** esnaf yarısını öder.
- **Bağımsız sahipler** haraca direnir; "dost" olanlar ödemez ama dokunmaz.
- Rakibin bölgesinde haraç: o ailenin öfkesi +6, gerginlik +4.
- **Tahsilat çarpanı** = 1 + (korku−50)/100×0,6 + (zeka−50)/100×0,4.
- Birikim en çok **3 haftalık**dır. Almazsan uyarı gelir; sonra esnaf ödemeyi keser (günlük %3,5).
- Rakip hâkim bölgede, koruma bitince esnaf geri alınabilir (günlük %1,2).
- **Tahsildar:** güvenilir (sadakat yeterli) bir adama **pay** verirsen haftada bir kendisi toplar; paranın %20'si onundur. Sadakat düşerse payı kendisi koparır (**zimmet**, %25'e kadar).

### 7.3 Görevler
`haraclan` (60 dk), `topla` (25 dk), `koru` (40 dk), `sozlesme`. Bir yere aynı anda yalnız bir adam gider. Adam yürüyerek gider; yol süresi eklenir.

## 8. Kişisel durum: ihtiyaçlar, huylar, hastalık

### Barlar
**Açlık, yorgunluk, stres, sıkıntı, hastalık, yara.** Bozulursa her şey etkilenir: **form** (0,55–1,0) işin, çatışmanın ve haraç şansının çarpanıdır. Uyku, yemek ve dinlenme zorunludur.

### Kişisel eylemler (25)
Yemek ($12), atıştır ($4), evde ye ($3), **içki** ($10; stres −25), sohbet/çevre edin ($8), bilardo, **kumar** (zar/poker/rulet), hamam ($15), sinema ($8), dua, antrenman, **ilaç** ($45), dinlenme… Her eylem çubukları değiştirir ve bir **huya** (özelliğe) puan yazar.

### Huylar (24)
Taksici dostu, gece kuşu, cilveli, mahalleli, soğukkanlı, dayanıklı, sağlıklı, sert bakış, dilbaz, iz bırakmaz, hesapçı, kavgacı, keskin göz, cömert, cimri, muhbir ağı, polisle iyi, vicdanlı, acımasız, kumarbaz, alkole düşkün, sinirli, temkinli, sabırsız… Sürekli yaptığın şey seni **o hâle getirir**; bunlar bonus ve bedel verir (cimri adamları küstürür, alkolik isabeti bozar).

### Hastalıklar (10) ve salgın
Grip, zatürre, ateş, mide, tifüs, verem, difteri, kolera, İspanyol gribi, veba. Her birinin süresi, ağırlığı, bulaşma hızı ve ilaç etkisi farklıdır; ağırı iş yapmanı engeller (çalışma engeli). **Salgın:** kışın ayda %14, diğer aylarda %5 ihtimalle şehirde çıkar; sönene kadar sürer.

## 9. Beceriler ve yol

### Beceri ağacı (üç dal)
- **Silah:** nişancılık, tabanca, uzun namlu, hafif otomatik, hızlı el, yakın dövüş, silah bakımı.
- **Yol & direksiyon:** direksiyon, kaçış sürüşü.
- **Sokak & söz:** ikna, gözdağı, pazarlık, sokak aklı.

Puan 0–100, seviye = puan/20. Üst beceri belli puana gelmeden açılmaz. Eylemler becerileri besler; **kullanılmayanlar yavaşça körelir**.

### Yol (kanun / gölge / korku / kulis)
Karar kartlarındaki seçimlerin yol puanını büyütür. Seviyeler **25 ve 50**. Yol yüksekse somut avantaj getirir (yasal gelir çarpanı, haraç çarpanı vb.). **Dönemler** hangi yolun işlediğini değiştirir: sakin, reform, skandal, cete savaşı, refah, baskı.

### Ün (6 eksen)
Servet (logaritmik), korku, sevgi, saygı, dikkat (= polis arama), aile. Bu eksenler hem kararların başarısını hem rakiplerin ve şehrin sana tavrını belirler.

### Seviye
Statü ekibin ve mahalle sayına göre: **0 Sokak çocuğu, 1 Haraççı, 2 Kaptan (1 mahalle), 3 Underboss (2–3), 4 Don (4+)**. Kartlar, talepler ve para ölçekleri seviyeye bağlıdır.

## 10. Ekip ve adamlar

- En çok **8** adam. Tutmak $100 kirli, aylık maaş **$40** (ödeyemezsen sonuncusu gider).
- Her adamın statları: **yumruk, bıçak, zeka, acımasızlık, sadakat**; bir de geçmişi: **sabıka** (temiz, küçük, ağır, aranan), eski çalıştığı rakip aile, muhbir olup olmadığı.
- **Sabıka** polis/rakip ilgisini çeker; aranan adam günlük ~%0,5 ihtimalle yakalanır. **Muhbir** günlük %1,2 ihtimalle bilgi sızdırır; fark edilirse ifşa olur.
- **Sadakat** düşük adam zimmetine geçirir, tahsildar olamaz, gidebilir.
- Adamlar **silah** taşıyabilir (§14). Hapse girenler geri dönmek için süre bekler.
- Aile kültürü adam maliyetini, sadakatini ve ölüm oranını etkiler.

## 11. Mahalle işleri (nüfuz kazanma)

| İş | Bedel | Bekleme | Etki |
|---|---|---|---|
| Himaye | $120 kirli | 3 gün | Esnafa koruma; mahalle nüfuzu |
| Hediye | $200 temiz | 3 gün | Sevgi kazanır |
| Göz dağı | $150 kirli + adam | 5 gün | Güçlü ama rakibin öfkesi +20 |
| Yatırım | $400 temiz | ayda bir | Mahalle ilerlemesi +35 |

Nüfuz artışı (1 − mevcut nüfuz/120) ile küçülür: ne kadar hâkimsen o kadar zor artar. **Fetih** için hedef mahalledeki rakipten fazla nüfuz ve komşu bir mahalleye sahip olmak gerekir.

**Rakipler de fethe çıkar:** her ay her aile, komşu mahallelere nüfuz atar (güç, öfke ve saldırganlıkla). Garnizon ve huzur bu saldırıyı azaltır.

## 12. Kirli para: aklama, bodrum, vergi, polis

### Aklama
- Kapasite: yasal gelirin **%30'u** (çamaşırhane varsa **%50**, $1200).
- Komisyon **%20**, vergi **%10**.
- Fazla aklama **mali şüphe** üretir (aşan² × 0,02); 50+ şüphede **vergi denetimi/federal** gelir.

### Bodrum (kaçak içki)
- Kur: $400; gizli oda: $500. Hacim ≤ 60, stok ≤ 300.
- Hammadde **$3,5**, satış **$8,0** (kâr marjı ~%130); **talep $25/gün** (rakip sahipler arttıkça büyür).
- Bölge: Southside. O bölgenin hâkimi başka aileyse **pay** (%15) ödersin; ödemezsen baskın (ofke +35).
- **Polis aşamaları:** Temiz (<25), Gözetim, Soruşturma, **Arama emri** (75+). Aşama arttıkça rüşvet maliyeti ve baskın ihtimali artar.

### Polis (arama)
**Arama** (dikkat) şehrin sana bakışıdır. Baskınlar, gece devriyesi, ifade çağrıları, rüşvet buradan türer. Düşürmek için çay parası, ifade, nüfuz ya da sessiz kalmak gerekir.

### Nüfuz satın alma
Dokunulmazlık: **polis, yargıç, siyasi** (her $400 +15; ayda −6 eriyip gider). **Federal eşik 60.** Malikâne $12000, parti $500, avukat $1500. Rüşvet bedeli yeteneklerle ve aile kültürüyle düşer.

## 13. Borç, kumar, kötü yol

- **Tefeci:** limit $4000, aylık %10 faiz; ödenmezse dükkânı alır (**"Tapusuz kaldın"** kazanımı).
- **Babadan kalan borç** (Southside kökeninde): $2400, taksit $150, %1 faiz.
- **Kumar** (zar, poker, rulet): sıkıntıyı alır, parayı yer, **kumarbaz** huyunu besler.
- **Soygun:** 3 günlük bekleme, risk ve ün etkisi.
- **Hapis:** süre dolana kadar oyun akmaz; borç, dükkân, adamlar yükü taşır. **Rezillik** ve **kötü** puanı (kötü yol) birikir; 25+ "Suç yolu" etiketi, 30 üstü dürüst zaferi engeller.

## 14. Silahlar ve çatışma

Silahlar: **yumruk, bıçak, tabanca, pompalı, tommy gun** (hasar, menzil, şarjör, sapma farklı). Silahlık (`silahlik.gd`): envanter, parça, **aşınma/tamir**, **imzalı silah**. Beceri ağacı hasarı, sapmayı, doldurma süresini etkiler. İzinsiz silah devriyeye yakalanırsa rüşvet/ceza.

**Karşılaşma** (yolda grupla): konuş, blöf, rüşvet, kaç, saldır. Çatışma şu an iki yolla çözülür: otomatik hesap ya da 3D savaş sahnesi (kendi gücün + adamların + silahların + form + zar). Sonuç: yara, ölüm, ün, haber, gazete.

## 15. Kirli işler

Kurye, korkutma, borç tahsili, dövdür, yangın, **vur (suikast)**, soygun, baskın, çatışma. Her işin: gereken kişi sayısı, zorluk, ödül, süre, ün, arama ve yol etkisi vardır. **Yaklaşım:** sessiz / normal / sert — sessiz yavaş ve güvenli, sert hızlı ve gürültülü.

## 16. Meslekler

Taksi, hamal, berber, katip: maaş, fiyat ve **avantaj** ("perk") verir. Meslek aynı zamanda beceri besler (taksi → sürüş, berber → ikna) ve hayat tipini şekillendirir.

## 17. Zafer yolları

1. **Dürüst iş:** 4 işletme, $12000 temiz, arama ≤15, hiç haraç yok, ≤2 adam, kötü ≤30; **2 ay** sürdür.
2. **Belediye başkanı:** ≥2 mahalle, 2. yıldan sonra, **12. ay seçim**, kampanya fonu $6000, oy ≥%50.
3. **Hâkimiyet:** 5 mahalle, 2 ay boyunca elde tut.

**Kazanımlar** (19): Dürüst iş, Belediye Başkanı, Şehrin Efendisi, Tapusuz kaldın, Mahkemelik, Kâğıtla düşen, Demir parmaklıklar, Dedenin Tahtı, Kan Borcu, Yuva, Baba/Anne oldun, Malikâne sahibi, Miras, Üç kuşak, Baba, Saygın iş adamı, Rezil haraççı, Şanslı el, Dibe vurdun.

## 18. Karar kartları (ikilemler)

Düzenli aralıkla gelir; 17 kart: Dolan kapıda, Esnaf şikâyeti, Belediye ihalesi, Tefecinin adamı, Muhbir, Gazeteci, Mahalle şenliği, Aile teklifi, Baskın ihbarı, Belediye seçimi, Kaldırımda cüzdan, Pazarcı teklifi, Rakip sevkiyatı, Adamlar pay istiyor, Koruma parası, Ruhsat ve arama, Rakip esnaf.

- Her kartta **yasal / gölge / korku / kulis** seçenekleri vardır; bedeli, riski ve izi farklıdır.
- Kartın görüneceği seviye aralığı vardır, para miktarı statüye göre ölçeklenir.
- **Süre:** 1 oyun günü. "Sonra karar ver" kartı sol kutuya alır. Cevapsız bırakma **stres +8** ve karta özel ceza getirir (örn. baskın ihbarında kirli paranın %35'i).
- Seçimin huyuna işler (örn. sert seçenek → acımasız).

## 19. Süreli fırsatlar, talepler, ihmalin bedeli

Ayrıntılı: [FIRSATLAR.md](FIRSATLAR.md). Özet:

- **Fırsat:** her 1–2 günde bir, 180 dk'lık pencerede, yakında bir iş yerinde: sahipsiz mal, acele yük boşaltma, icralık mal satışı, kaçan borçlu, dükkân nöbeti. **Bizzat** ya da **adam göndererek** yapılır; kaçırırsan sıkıntı +8.
- **Talep (şehrin ilgisi):** tanınırlık arttıkça aile haracı, komiser ifadesi, rakip esnaf fiyat kırma gibi talepler gelir; cevapsız bırakmak tamirat, itibar, ceza ve arama getirir. **Sakin günler** üst üste darbeyi engeller.

## 20. Aile sistemi

Ayrıntı: [AILE_SISTEMI.md](AILE_SISTEMI.md). Oyuncu bir kişi değil, bir **ailenin başıdır**.

- **Köken:** belirsiz, İrlandalı, İtalyan, Yahudi tüccar, eski Amerikalı, Doğu Avrupalı işçi, Güney'den göçen, Çinli. Küçük bonus ve bedel verir ve hangi geleneklerin ucuz olduğunu belirler.
- **İnanç:** dindar, ılımlı, dünyevi, batıl, yüzeysel.
- **Değerler:** ikili seçimler.
- **Gelenekler:** 3 slot, 30+ seçenek (6 grup: kutsal/cemaat, kan/sadakat, ticaret/para, güç/savaş, gizlilik/bilgi, siyaset/toplum, aile hayatı). Her gelenek bonus **ve** bedel; bazıları birbiriyle **çatışır**. Yeni gelenek ilk **90 gün yarım etki** verir; aynı slot 1 yıl değişmez; değiştirmek **Aile Namı** harcar.
- **Etki anahtarları:** adam maliyeti/sadakat, meşru/haram gelir, rüşvet, aklama, isabet, sevgi/korku/saygı, dikkat, gizlilik, doğurganlık, çocuk gelişimi, miras kaybı, polis/federal ilgi, mahalle desteği…
- **Miras (nesil):** ölünce mirasçı seçilir; servet, borç, düşmanlar ve gelenekler devredilir. Mirasçı ilk gelenek değişikliğini Aile Namı kaybetmeden yapabilir. Kazanımlar: *Miras*, *Üç kuşak*.
- **Evlilik ve çocuk:** *Yuva*, *Baba/Anne oldun* kazanımları; çocuk gelişimi aile gelenekleriyle hızlanır/yavaşlar.

## 21. Dedenin mirası (başlangıç hikâyesi)

Dedenin dağılmış mafyasından 4 grup kalmıştır: **Rıhtım Kardeşliği** (Docks, korkak), **Demiryolu Çetesi** (Flats, düşman), **Kasap Sokağı Birliği** (Southside, bağımsız), **Eski Muhafızlar** (Eastside, sadık). Oyuncu başta "kimse"dir; **tanınırlık** (güç, ekip, ün, dokunulmazlık) arttıkça kararlar açılır:

| Tanınırlık | Açılan karar |
|---|---|
| 10 | Grupları gör |
| 20 | **Himaye** |
| 40 | **Lağvet** / İntikam (yık) |
| 60 | **Birlik** (hepsi bağlıysa dedenin tahtı) |

Başarı = etkin güç / karşı güç (grubun gücü + patron ailenin desteği). Kararlar diğer grupları da etkiler (sadıklar sevinir, korkaklar eğilir, dik duranlar kızar).

## 22. Rakip aileler, diplomasi, savaş

### Öfke ve gerginlik
Her NPC ailenin sana **öfkesi** vardır (aylık ×0,8 sönmesi). Haraç, göz dağı, mahalle fethi öfke artırır. **Gerginlik** (iki taraf arası) 2–3 kademeyle **savaşa** çıkabilir.

### Savaş
Savaş halinde: ailenin adamları işyerlerine, bodruma ve adamlarına saldırır; kasası ve gücü onu belirler. Barış teklif edilebilir (bedelle).

### İttifak (yeni)
- **Teklif:** $400 kirli; ofke ≥45 ise ya da savaştaysan kabul etmez.
- Başarı şansı = 0,3 + karizma×0,03 + (gerginlik<3: 0,15) − ofke/150 (0,1–0,85).
- **60 gün** sürer. Müttefik aile **baskı yapmaz**, talep göndermez, gerginlik yazılmaz; ayda %50 ihtimalle $40 kirli hediye gönderir.
- Müttefikin bölgesinde nüfuzun 15'i geçerse ittifak bozulur (ofke +20).

### Hediye
$120 kirli → ofke −12.

### Baskı
Aileler yeterince öfkelendiyse **talep ve baskı** yollar (§19). Kötü giden diplomasi "ittifak" kartlarında da görünür.

## 23. Koz (şantaj) ve sır

Defterde kayıtlı **sırlar**: muhbir, ihanet, zimmet, namussuz, polis. **Araştır** $60, 3 gün. Elindeki kozla:
- **Santaj** (aylık $50 gelir),
- **Ele ver** (rakibi polise),
- **Sızdır** (gazeteye),
- **Kalkan** (30 gün koruma).

Defterdeki düşmanlar, ekranın solundaki **Kara Defter panosunda** da görünür.

## 24. Araba

| Araba | Fiyat | Hız | Tank | Bakım | Not |
|---|---|---|---|---|---|
| Ford Model T | $600 | 2,0 | 30 | $30 | Ucuz, arızalı |
| Buick Master Six | $1800 | 2,6 | 45 | $70 | Hızlı, biraz pusuya dayanıklı |
| Packard Twin Six | $4200 | 3,2 | 60 | $140 | Gösterişli, sağlam, pusuya zor yakalanır |

Yakıt $1,8/birim; arıza şansı vardır. **Kolaylık** (ekip + para + mahalle) arttıkça yakıt/bakım/arıza derdi azalır. Direksiyon becerisi hız ve arıza şansını iyileştirir.

## 25. Gazete ve olaylar

- **Harbor Herald:** günlük (haftalık Pazartesi) gazete. Sabah basılır; iş ilanları yalnız okuyunca güncellenir. Kayıt defterindeki **kamuya açık** olaylar (çatışma, baskın, rakip ölümü) haber olur.
- **Tarihî olaylar:** Yasak dönemi, 1929 çöküşü gibi gerçek tarihler takvime işlenir; dönemler oyunu etkiler.
- **Meydan etkinlikleri:** miting, şenlik, polis imhası, isyan, idam. Katılabilirsin; ün ve nüfuz etkisi vardır.
- **Bayramlar, reklam, emlak fiyatları.**
- **Olaylar:** rastgele durum olayları ([OLAYLAR.md](OLAYLAR.md)), 5 veri dosyasında yüzlerce metin.

## 26. Şehir ve atmosfer

Canlı 3D şehir: **araba trafiği, yayalar, sakinler** (isimli siviller, günlük rutin), bulutlar, **hava/ışık**, gece-gündüz, sis (`V`). Geniş caddeler, yeni araba modelleri. Sakinlerin konuşmaları ve söylentileri **bilgi** kaynağıdır.

### Hava
Hava mevsime göre değişir ve birkaç gün sürer: açık, bulutlu, yağmur, kar, sis. Yağmurda zemin ıslanır, yayalar şemsiye açar, fırtınada şimşek çakar; kar yerde birikir ve erir (şimdilik çatı ve ağaçlarda birikmez).

### Mahallelerin görünüşü
Her mahallenin kıyafeti, şapkası, araçları, kalabalığı ve sokak sohbetleri farklıdır; bazılarında isimler de değişir. Yalnızca görseldir, dengeyi etkilemez.

### Sinematikler
Yeni oyunun girişinde ve bir mahalle senin olduğunda oynar. Esc, Boşluk ya da Enter ile geçilir.

### Gün sonu özeti
Her sabah 07:00'den sonra kasaya giren-çıkan para ve önemli olaylar gösterilir. Penceredeki kutuyla kapatılabilir; gelir-gider defterindeki düğmeyle istediğin zaman açılır.

## 27. Menü ve sunum

Ana menü canlı 3D bir **çalışma odası**dır: kayıttaki duruma göre dolar (silahlık, defter, harita, fotoğraflar). **Kara Defter** düşman panosu. Yükleme ekranında süzülen bina parçaları ve ipuçları. HUD'da yırtık kâğıt etiketler, pirinç düğmeler, profil halkası; duraklatınca HUD animasyonları donmaz.

## 28. Kayıt ve telemetri

- **Kayıt:** F6 kaydet, F9 yükle, ana menüden "Devam Et". 5 yuva ve her oyun ayında bir otomatik kayıt.
- **Yedek:** her yuvanın bir önceki hâli `.yedek` olarak saklanır; asıl dosya bozulursa o açılır.
- **Sürüm:** eski sürümün kaydı açılır, sonradan eklenen alanlar varsayılanla dolar. Daha yeni bir sürümün kaydı eski oyunda açılmaz. (Geliştirici: kayıt yapısı değişince `kayitlar.gd` içindeki `SURUM` ve `guncelle()`.)
- **Telemetri:** oyun içinde olan olaylar **yalnızca yerelde** `user://telemetri.log` dosyasına yazılır; hiçbir yere gönderilmez; headless testte kapalıdır.

## 29. Denge testi (geliştirici)

Başsız simülasyon: `godot --headless --path godot -- --denge=<mod>,<gün>` (modlar: boş, bakım, bot, iyi, özenli, kötü, işçi, koz, viski). Hedef: hatasız 0 SCRIPT ERROR, dürüst yol ile suç yolu aynı büyüklükte kazanç. Güncel hedef: viski botu 180 günde ≈ $3,8k kirli; dürüst özenli bot ≈ $3,0k temiz + 4 dükkân.

---

## Ek: Şu an eksik ya da erteli olanlar

- Ayarlar menüsü ve **rehber** (onboarding): kullanıcı isteğiyle ertelendi.
- İngilizce yerelleştirme, mahallelerin zamanla 2–3 ailede toplanması, işletme üretim zincirleri, çatışma okunabilirliği, ayrı aile ekranı.
- Savaşın ve silahlı çatışmanın 3D sahnesi ve bazı kart zincirleri bölüm bölüm geliştirilecek.
