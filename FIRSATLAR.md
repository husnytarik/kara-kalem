# Süreli İşler: Fırsatlar, Talepler, İhmalin Bedeli

Oyuncu beklerse bir şey kaçırır ya da öder. Bu belge o baskıyı kuran kuralları ve sayıları anlatır.

Kaynak: `godot/scripts/core/firsat.gd`, `ilgi.gd`, `kartlar.gd`, `isletme.gd`, `oyun.gd`, `kisisel.gd`.
Arayüz: `godot/scripts/ui/firsat_kutu.gd`, `ev_isaret.gd`, `arayuz.gd`.

Zaman ölçüsü: hız ×1'de 1 gerçek saniye = 8 oyun dakikası. 1 oyun günü = 1440 dakika.

## 1. Süreli fırsatlar

### Nasıl gelir

- İlk fırsat oyunun ertesi günü, sonrakiler 1–2 günde bir (+0–4 saat) duyurulur. Duyuru yalnız 08:00–17:59 arasında yapılır.
- Yer: oyuncuya 35–230 m uzaklıkta, erişilebilir ve boş olmayan bir iş yeri. Uygun yer yoksa en yakınlardan biri.
- Başlangıç: duyuru + yürüme süresi + 150–390 oyun dakikası, saat başına yuvarlanır.
- Pencere: 180 oyun dakikası (hız ×1'de yaklaşık 22 gerçek saniye).
- %40 ihtimalle iki farklı fırsat, iki farklı yerde, **aynı saatte** açılır.
- Ölçek = 1 + 0,6 × oyuncu seviyesi (0 sokak çocuğu … 4 don).

### Türler

| Fırsat | Peşin | Sonuç | Adam gönderilir mi |
|---|---|---|---|
| Sahipsiz mal | $30 × ölçek, kirli | %18 polis baskını: peşin ve mal gider, arama +12. Aksi halde $55–94 × ölçek kirli kâr (peşin geri gelir), arama +2 | Evet |
| Acele yük boşaltma | Yok | $16–29 temiz, yorgunluk +14, açlık +8, mahalle sevgisi +1 | Hayır |
| İcralık mal satışı | $60 × ölçek, temiz | %18 mal çürük: peşinin yarısı döner. Aksi halde peşinin 1,6–2,3 katı temiz | Hayır |
| Kaçan borçlu | Yok | $35–74 × ölçek kirli, mahalle sevgisi −2. Bizzat gidip hiç adamın yoksa %35 yaralanma (18) | Evet |
| Dükkân nöbeti | Yok | $12 × ölçek kirli, mahalle sevgisi +5, nüfuz +2. Bizzat gidip hiç adamın yoksa %25 yaralanma (15) | Evet |

Yük boşaltma ve icralık satış kazancı ölçekle çarpılmaz; icralık satışta peşin ölçekli olduğu için dönüş de büyür.

### Yapma yolları

- **Bizzat:** pencere açıkken binanın içinde "İşi yap". Yorgunluk +8, sıkıntı −20 (fırsata özel etkiler ayrıca eklenir).
- **Adam göndermek:** boşta ve o gün henüz yollanmamış bir adam. Başarı ihtimali %40 + beceri/2 (puan başına yarım yüzde). Başarırsa sahipsiz mal, borçlu ve nöbette kazanç %60'a iner. Başaramazsa adam 2 gün yaralı, iş yanar, peşin geri gelmez.
- **Erken gelmek:** "Burada bekle" zamanı pencerenin başına sarar.
- **Kaçırmak:** fırsat silinir, sıkıntı +8.

## 2. Talepler (şehrin ilgisi)

### İlgi puanı

İlgi = büyük olan: tanınırlık, ya da (temiz + kirli) / 35 (para payı en çok 60).

| Puan | Ekrandaki karşılığı |
|---|---|
| 12 altı | kimse seni tanımıyor |
| 12–27 | adın duyulmaya başladı |
| 28–49 | gözler üstünde |
| 50 ve üstü | şehrin hedefindesin |

- 5. günden sonra her gün (ilgi − 8) × %0,45 ihtimalle talep gelir, en çok %34.
- Aynı anda 1 açık talep; ilgi 60+ ise 2.
- Ağırlıklar: aile 3 · komiser 0,8 + arama/18 · rakip esnaf 1,8 (yalnız dükkân varsa).
- Son süre: 2 gün sonra saat 20:00.

### Türler

| Talep | Bedel | Seçenekler | Cevapsız kalırsa |
|---|---|---|---|
| Aile haracı | Paranın %10'u ($25–600) | Öde (öfke −6). Kapıyı göster: 3+ adam; başarı %35 + adam başı %8; her durumda öfke +12; başarısızsa ceza hemen uygulanır | Dükkân varsa: tamirat (bedelin %80'i), itibar −20, 4 gün kapalı. Yoksa: paranın %25'i (en çok $400), yara 22, stres +18 |
| Komiser ifadeye çağırıyor | Paranın %5'i ($10–300) | Çay parası (arama −5). İfade ver: yorgunluk +15, stres +10, arama −2 | Bedelin iki katı ceza, arama +14, stres +12 |
| Rakip esnaf fiyat kırıyor | Dükkânın haftalığının %60'ı ($15–400) | İndirim ve ilan (itibar +6) | İtibar −25, 8 gün gelir ×0,55 |

### Sakin günler

Cevapsız (ya da geri tepen) talep, gece polis baskını, cevapsız baskın ihbarı ve dükkâna kesilen cevapsız kartlar 3–5 günlük sükûnet başlatır: yeni talep, yeni karar kartı ve aile baskısı gelmez. Fırsatlar gelmeye devam eder. Amaç, üst üste darbelerle toparlanamaz hale gelmeyi önlemek.

## 3. Süreli karar kartları

- Kart açıldıktan sonra cevap süresi 1 oyun günü. "Sonra karar ver" kartı sol kutuya alır.
- İlgi 40+ iken kartlar arası süre kısalır.
- Süre dolarsa her kartta stres +8, aynı kart 12 gün dönmez, ayrıca:

| Kart | Susmanın bedeli |
|---|---|
| Dolan kapıda | arama +12 |
| Muhbir, gazeteci | arama +8 |
| Baskın ihbarı | kirli paranın %35'i gider, arama +8, sakin günler |
| Tefecinin adamı | borç +%10 |
| Adamlar pay istiyor | her adamın sadakati −12 |
| Aile teklifi | o ailenin öfkesi +10 |
| Koruma parası, ruhsat, rakip esnaf | rastgele bir dükkân: itibar −15, 5 gün kapalı (rakip esnafta gelir yarıya), sakin günler |
| Diğerleri | ilgili mahallede sevgi −3 |

## 4. İhmalin bedeli

### Dükkân

- Raf günde 7 puan boşalır. Gelir çarpanı raf/35 + 0,15 (0,15–1 arası): raf yaklaşık 30'un altına inince gelir düşer.
- "Mal al": haftalığın %80'i × boşalan oran, temiz para.
- Sadakati 65+ personel varsa sipariş ona bırakılır: raf 25 altında kendisi alır, %25 pahalı.
- 7 günden uzun uğranmazsa: itibar günde −0,4 (personelsiz −1,5); her personel her gün 0,09 × (1,2 − sadakat/100) ihtimalle haftalığın %30–80'i kadar parayı kasadan götürür.

### Haraç

- Tahsildar kendiliğinden toplamaz. Ya "Haracı topla" denir ya da sadakati 55+ bir adama %20 pay verilir; o zaman haftada bir kendisi toplar ve her tahsilatta sadakati +0,5.
- Güvenilir tahsildar kalmazsa pay düzeni bozulur.
- Birikim haftalığın 2,9 katına ulaşınca uyarı gelir; sonra her gün %3,5 ihtimalle esnaf ödemeyi keser.

### Beden

Açlık 75+, yorgunluk 80+ ya da ağır hastalık (ağırlık 45+) mesaiyi engeller.

## 5. Ekranda

- Sol kutu: ertelenmiş kart ("Aç") ve en fazla 4 süreli iş, geri sayım ve "Git".
- Haritada elmas "!" işareti: TALEP / FIRSAT / ŞİMDİ ve kalan süre.
- Bina panelinde işin açıklaması ve düğmeleri.
- **O** tuşu süreli işe yürütür; her basışta sıradakine geçer.

## 6. Denge ölçümü ve açık sorular

Otomatik simülasyon, 180 gün (`--denge=iyi,180` ve `--denge=ozenli,180`):

| Oynayış | Temiz para | Dükkân |
|---|---|---|
| Eski sürüm, "iyi" bot | $1340 | 1 |
| Yeni sürüm, "iyi" bot (yeni sistemleri yok sayar) | $1367 | 0 |
| Yeni sürüm, "özenli" bot (fırsat ve talepleri takip eder) | $2584 | 4 |

"Özenli" bot fırsatlara ışınlanır; sonuç üst sınır sayılmalı.

Açık kalanlar:

- Fırsat sıklığı ve pencere süresi gerçek oyunda henüz oyuncu geri bildirimiyle ayarlanmadı.
- Şiddet ağırlıklı "bot" oynayışı 180 günde çöküyor (para ve adam kalmıyor). Şehrin ilgisi kapatıldığında da çöküyor; asıl neden ayrıştırılmadı.
