# Kara Kalem · HUD ve buton listesi

İkon biçimi: **192×192 PNG, şeffaf zemin**, `godot/assets/ui/icons/<ad>.png`. Oyunda yaklaşık 30–32 px görünür, o yüzden silüet sade ve kalın olmalı.
Mevcut ikonlar: `HUD_mevcut_ikonlar.png`.
Durum: ✅ ikonu var · ⚠ var ama uymuyor ya da paylaşımlı · ❌ ikon yok (yazı/glif ya da kodla çizim)

## 1. Üst çubuk
| Öğe | Dosya | Durum |
|---|---|---|
| Cep saati (sol üst) | kodla çiziliyor | ❌ |
| Tarih / mahalle / mevsim kutusu (mahalle bayrağı ⚑) | — | ❌ |
| Durum yazısı: Duraklatıldı / Çalışıyor | — | ❌ |
| Temiz para | temiz | ✅ |
| Kirli para | kirli | ✅ |
| Ekip (yanımda/toplam) | ekip | ✅ |
| Polis arama | arama | ✅ |
| Ün | un | ✅ |
| Açlık çubuğu | — | ❌ |
| Yorgunluk çubuğu | — | ❌ |
| Stres çubuğu | — | ❌ |
| Sıkıntı çubuğu | — | ❌ |
| Hasta uyarısı ✚ | — | ❌ |
| Hız: Duraklat / ×1 / ×2 / ×3 | yazı (II ▶ ▶▶ ▶▶▶); kullanılmayan hiz_durdur, hiz_3 var | ❌ ×1, ×2 |
| Panel kapat ✕ | yazı; kullanılmayan kapat (kemik) var | ❌ |

## 2. Köşe menüleri
| Sol alt | Kısayol | Dosya | Durum |
|---|---|---|---|
| İş | J = işe git | is | ✅ |
| Garaj | | garaj | ✅ |
| Hedefler | | emir | ⚠ işaret eden el |
| Silahlar | G | guc | ✅ |
| Beceri | Y | saygi | ⚠ şapka |
| Oyuncu madalyonu ("Ben") | P = durum | ui/profil.png | ✅ |

| Sağ alt | Kısayol | Dosya | Durum |
|---|---|---|---|
| Aileler | K | aileler | ✅ |
| Adamlar | T | adamlar | ✅ |
| Mahalleler | B | bolgeler | ✅ |
| Polis | | polis | ✅ |
| Defter | F | bilgi | ⚠ "i" rulosu, deftere benzemiyor |

Ayrıca: çeyrek daire zemin, düğme halkası ve hover'da açılan kâğıt etiket (şu an kodla).

## 3. Diğer sabit HUD
| Öğe | Durum |
|---|---|
| Hedef kutusu ("!"; başlıklar: Hedef, Tehlike, İhtiyaç) | ❌ üç ayrı simge olabilir |
| Haber kutusu (sol alt; iyi / kötü / uyarı / bilgi satırları) | ❌ |
| Ev yön işareti ve ok | ❌ kodla |
| İş yön işareti (çanta) ve ok | ❌ kodla |
| Karakter etiketi ("Sen · 1 kişi") ve seçim halkası | ❌ |
| Mahalle hover ipucu | ❌ |
| Alt kısayol yazısı | ❌ tuş simgeleri olabilir |

## 4. Harita bina rozetleri (yuvarlak, siyah-beyaz basılıyor)
| Tür | Dosya | Durum |
|---|---|---|
| Evin | bina_ev | ✅ |
| İş yerin | is | ⚠ portre; çanta ya da iş önlüğü gibi ayrı ikon gerek |
| Senin işletmen | bina_gelir | ✅ |
| Kiralık / satılık | bina_gelir | ⚠ ayrı "satılık tabelası" gerek |
| Yemek | bina_yemek | ✅ |
| Konaklama | bina_ev | ⚠ evle aynı |
| Adam bulunur | bina_adam | ✅ |
| İş yeri (genel) | is | ⚠ |
| Resmî kurum | polis | ⚠ banka, belediye de polis görünüyor |
| Özel mekân | bina_ozel | ✅ |

Ek olarak `assets/ui/bina/` içinde binaya özel çizimler var; varsa genel ikonun yerine geçiyor.

## 5. Sağ panel butonları
Panel butonu ikonunu metindeki kelimeden seçiyor; eşleşme yoksa **şapka (saygi)** basılıyor. Çoğu butonda bu yüzden şapka var. Aşağıda öneri olarak ihtiyaç duyulan ikon adı yazıyor.

### Bina
| Butonlar | Gereken ikon |
|---|---|
| Dışarı çık | kapi ✅ |
| Mahalle bilgisi | bilgi_rulo ✅ |
| Buraya git · İş yerine git | ok ✅ |
| 1 saat bekle · Pencere başında bekle | saat ✅ |
| Sabaha kadar uyu / kal | yastik ✅ |
| Gazeteyi oku | gazete ❌ |
| Mesaiye başla · Burada çalış · Mesaiyi bırak | mesai ❌ |
| Satın al · Devral · Kirala · Kirayı bırak · Dönüştür | tapu, anahtar ❌ |
| Haraç bağla / Haracı topla | tehdit, haraci_topla ✅ |
| Koru | koru (kalkan) ❌ |
| Kirli iş · Ekip seç · Gönder · Vazgeç · Pusuya yat | kirli_is, pusu ❌ |
| Dostluk kur · Adam tut | tokalasma ✅ |
| Fiyat ayarı · Çırak tut · Usta tut | fiyat_etiketi, personel ❌ |
| Soruştur · Kov · İnfaz et | sorustur, kov, infaz ❌ |

### Bina eylemleri (şu an ikonsuz)
Yemek ye · Atıştır · Evde ye · İçki iç · Sohbet et · Bilardo · Kumar masası · Hamam · Film izle · Sessizce otur / dua · Antrenman · İlaç al · Biraz uzan

### Aileler, adamlar, defter
| Butonlar | Gereken ikon |
|---|---|
| Himaye · Lağvet · İntikam | himaye, lagvet, intikam ❌ |
| Barış teklif et | baris ❌ |
| Muhbir azalt / güçlendir | muhbir ❌ |
| Deftere yaz · Araştır | defter, sorustur ❌ |
| Koz: Şantaj · Ele ver · Kalkan · Sızdır | santaj, ele_ver, koru, sizdir ❌ |
| Affet · Tazminat iste · Hesaplaş | affet, tazminat, infaz ❌ |
| Defter ağırlığı 1 / 2 / 3 | pim ya da damga ❌ |
| Adam çıkar · Mahalleye git | kov ❌, ok ✅ |
| Himaye sat · Ziyafet ver · Rakibi sindir · Yatırım yap | himaye, ziyafet, tehdit, yatirim ❌ |

### Silah, garaj, iş, polis, nüfuz
| Butonlar | Gereken ikon |
|---|---|
| Silah al / sat · Eline al · Taşı · Ayrıntı | silah türleri: tabanca, pompali, otomatik, tufek, bicak, sopa ❌ |
| Mermi kutusu · Evden al · Eve bırak · Bagaja | mermi, bagaj ❌ |
| Poligon · Bakım yap · Geliştir · Adlandır | hedef, bakim, gelistir, kalem ❌ |
| Gözlük yaptır · Ruhsat çıkar · Emanetten geri al | gozluk, ruhsat ❌ |
| Benzin al · Arabaya bin / Yürü · Araç sat | benzin, araba, yuru ❌ |
| Başvur · İşten ayrıl · İşletme al | basvur, ayril, tapu ❌ |
| Borç öde · Tefeciden al · Aklama % · Çamaşırhane al | borc, tefeci, aklama ❌ |
| Rüşvet · Aylığa bağla · Avukat tut | rusvet, avukat ❌ |
| İmalathane kur · Üretim hacmi · Gizli oda · Malı sakla | madde ✅ (kullanılmıyor), gizli_oda ❌ |
| Kampanya fonu · Küçük soygun · Parti ver · Malikâne · Bağış | sandik, soygun, parti, malikane, bagis ❌ |

### Kişisel ("Ben" paneli)
Silahlar · Beceri ağacı · Ailem · Nüfuz · Kazanımlar · Konuş · Eş ara · Aileyi kur → ailem, nufuz, kazanim, konus, yuzuk ❌

### Sokak grubu paneli
Konuş / karşılaş · Yanına git · Kovala · Kovalamayı bırak → konus, kovala ❌ (karşılaşma seçenekleri de buton)

## 6. Ayrı ekranlar
| Ekran | Butonlar |
|---|---|
| Ana menü | Yeni oyun · Devam et · Çıkış |
| Karakter oluşturma | Rastgele · Geri · Oyuna başla · seçim düğmeleri · özellik çubukları |
| Duraklat | Devam · Kaydet · Yükle · Ana menü · Oyundan çık |
| Kayıt paneli | kayıt yuvaları · Geri |
| Gazete | Kapat · sekmeler: Haberler, Haftanın Özeti, İş İlanları, Emlak ve Fiyatlar, Meydan · Başvur |
| Kumar | Kapat · sekmeler: Zar, Poker, Rulet · bahis fişleri · Zarları at · Büyük/Küçük seçimi · Dağıt · Değiştir ve aç · Kırmızı/Siyah/Tek/Çift/1–18/19–36 · Sayıya yatır · Çarkı çevir |
| Savaş HUD | nişangâh · can çubuğu · silah/mermi yazısı · kontrol ipucu · Devam · Geri çekil |
| Karşılaşma / olay kartı | seçenek butonları · Tamam |
| Miras / oyun sonu | mirasçı seçimi · "Hayat burada bitsin" · Ana menü |

## 7. Ortak buton tasarımı
- Haller: normal, hover, basılı, pasif, seçili.
- Tipler: geniş panel butonu (ikon solda, ad, sağda fiyat etiketi, yükseklik 40), satır içi küçük buton (34), yuvarlak buton (hız, kapat), köşe menü madalyonu (46), sekme.
- Zeminler: sağ kâğıt panel, koyu deri kutu, kâğıt etiket, damga şeridi, ilerleme çubuğu.

## Önce çizilecekler
1. Açlık, yorgunluk, stres, sıkıntı, hasta
2. Hız düğmeleri (4) ve kapat
3. İş yerin, satılık, konaklama, resmî kurum rozetleri
4. Defter, Hedefler, Beceri köşe ikonları
5. Gazete, mesai, tapu/anahtar, koru, rüşvet, silah türleri (şapka tekrarını en çok bunlar azaltır)
