extends Node
# Oyun durumu ve kuralları (JS prototipinden taşındı: bolge.js, isyeri.js, savas.js ekip kısmı).
# 2D arayüz bu düğümün sinyallerini dinler; harita/3D bu düğümü yalnızca okur ve eylem çağırır.
# Eylemler {ok: bool, msg: String} döndürür.

signal degisti                 # durum değişti, arayüz yenilensin
signal mesaj(metin: String, tur: String)

const DAY := 1440
const DK_SN := 8.0             # 1 gerçek saniye = 8 oyun dakikası (hız ×1)
const HAKIM_ESIK := 35.0
const SERVET_MAX := 5
const HAVUZ := 600.0
const EKIP_MAX := 8
const EKIP_MAAS := 40
const EKIP_FIYAT := 100
const GARNIZON_MAX := 6
const WALK := 2.0              # adam hızı, metre / oyun dakikası
const DAYS_PER_MONTH := 10

const HARAC := [["Yok", 0.0], ["Hafif %8", 0.08], ["Orta %15", 0.15], ["Ağır %25", 0.25]]
var FAK := {
	"oyuncu": {"ad": "Sen", "renk": Color("e0b24a"), "saldirgan": 1.0},
	"marchetti": {"ad": "Marchetti Family", "renk": Color("c2506b"), "saldirgan": 1.0},
	"obrien": {"ad": "O'Brien Çetesi", "renk": Color("58a866"), "saldirgan": 1.25},
	"tammany": {"ad": "Belediye Makinesi", "renk": Color("5f8fc4"), "saldirgan": 0.35},
	"moran": {"ad": "Moran Çetesi", "renk": Color("9a7ad0"), "saldirgan": 1.15},
	"genna": {"ad": "Genna Kardeşler", "renk": Color("d4743a"), "saldirgan": 1.2},
	"tong": {"ad": "Hip Sing Tong", "renk": Color("3fb6b0"), "saldirgan": 0.8},
}
var FAK_SAL0 := {"marchetti": 1.0, "obrien": 1.25, "tammany": 0.35, "moran": 1.15, "genna": 1.2, "tong": 0.8}
const NPC := ["marchetti", "obrien", "tammany", "moran", "genna", "tong"]
const KOMSU := {
	"hilltop": ["downtown", "southside", "goldcoast", "gooseisland"], "downtown": ["hilltop", "eastside", "chinatown", "rivernorth"],
	"southside": ["hilltop", "eastside", "flats", "littleitaly"], "eastside": ["downtown", "southside", "flats", "pilsen"],
	"flats": ["southside", "eastside", "docks", "stockyards", "bridgeport"], "docks": ["flats", "stockyards", "bridgeport"],
	"goldcoast": ["hilltop", "littleitaly", "wicker"], "littleitaly": ["goldcoast", "southside", "stockyards"],
	"stockyards": ["littleitaly", "flats", "docks"], "chinatown": ["downtown", "pilsen", "streeterville"],
	"pilsen": ["chinatown", "eastside", "bridgeport"], "bridgeport": ["pilsen", "flats", "docks"],
	"wicker": ["goldcoast", "gooseisland", "humboldt"], "gooseisland": ["hilltop", "wicker", "rivernorth", "bucktown"],
	"rivernorth": ["downtown", "gooseisland", "streeterville", "oldtown"], "streeterville": ["chinatown", "rivernorth", "lincolnpark"],
	"humboldt": ["wicker", "bucktown", "logansquare"], "bucktown": ["gooseisland", "humboldt", "oldtown", "ravenswood"],
	"oldtown": ["rivernorth", "bucktown", "lincolnpark", "lakeview"], "lincolnpark": ["streeterville", "oldtown", "uptown"],
	"logansquare": ["humboldt", "ravenswood"], "ravenswood": ["bucktown", "logansquare", "lakeview"],
	"lakeview": ["oldtown", "ravenswood", "uptown"], "uptown": ["lincolnpark", "lakeview"],
}
const ACIKLAMA := {
	"hilltop": "Villalar, bankerler ve siyasetçiler. Para burada konuşur, ses çıkarmaz.",
	"downtown": "Belediye, banka, karakol ve gazete. Şehrin resmî yüzü.",
	"southside": "Senin semtin. Dar sokaklar, sadık halk, eski borçlar.",
	"eastside": "Göçmen mahalleleri, pazar yerleri, kalabalık apartmanlar.",
	"flats": "Demiryolu, depo ve atölyeler. Kimse ne yüklendiğini sormaz.",
	"docks": "Liman. Kaçakçılık, işçi sendikaları ve yarısı Marchetti'nin olan ambarlar.",
	"goldcoast": "Göl kıyısı konakları, kulüpler ve lüks oteller. Moran Çetesi'nin kuzey yakası; zenginler sessiz, kapıcılar sessizden de sessiz.",
	"littleitaly": "Dar sokaklar, zeytinyağı fabrikaları ve kilise çanları. Genna Kardeşler'in sözü burada kanundur.",
	"stockyards": "Mezbahalar, hayvan pazarı ve ağır sanayi. Koku ağır, işçiler sert, kimse yabancıya güvenmez.",
	"chinatown": "Çay evleri, çamaşırhaneler ve kapalı kapılar. Hip Sing Tong'un gözü her sokakta.",
	"pilsen": "Bohemya göçmenlerinin mahallesi: bira, kilise, kalabalık kiralık odalar.",
	"bridgeport": "Kanal kıyısı depoları ve demiryolu hatları. Herkesin payı var, kimsenin tam sahibi yok.",
	"wicker": "Polonyalı ve Alman işçi aileleri, kiliseler ve dernek salonları. Hafta sonu düğün, hafta içi grev.",
	"gooseisland": "Nehrin ortasında tabakhaneler, kömür ambarları ve dumanlı fabrikalar. Gece kimse adaya köprüden girmez.",
	"rivernorth": "Nehrin kuzey kıyısı: garajlar, depolar ve gece kulüpleri. Kiralık arabalar ve kiralık adamlar.",
	"streeterville": "Göl kıyısında yeni oteller ve gökdelen inşaatları. Para yeni, kurallar henüz yazılmamış.",
	"humboldt": "Büyük park, kayıkhane ve İskandinav-Alman mahalleleri. Sakin görünür, bodrumlarda bira kaynar.",
	"bucktown": "Keçi ağılları, ahşap evler ve demirhaneler. Yoksul ama inatçı bir semt.",
	"oldtown": "Alman birahaneleri, eski taş evler ve kilise korosu. Yasak geldi ama bira hiç bitmedi.",
	"lincolnpark": "Parkın kıyısında konaklar, hayvanat bahçesi ve şık lokantalar. Kuzeyin parası burada döner.",
	"logansquare": "Geniş bulvarlar, Norveçli ve Polonyalı aileler. Şehrin ucu: polis az, göz çok.",
	"ravenswood": "Banliyö treni, sebze bahçeleri ve tren depoları. Yük vagonlarında ne taşındığını kimse sormaz.",
	"lakeview": "Göl kenarı villalar, turnerler ve sayfiye otelleri. Burjuvazi eğlencesini sessiz sever.",
	"uptown": "Dans salonları, sinemalar ve film stüdyoları. Kuzeyin gece hayatı burada başlar.",
}
const KARAKTER := {
	"hilltop": {"sev": 0.8, "kor": 0.5, "ac": "Çekingen ve kibar: ziyafetle yumuşar; gözdağına polis çağırır."},
	"downtown": {"sev": 0.9, "kor": 0.7, "ac": "Resmî ve temkinli: sevgi de korku da zor işler."},
	"southside": {"sev": 1.4, "kor": 0.6, "ac": "Sadık halk: sevgiyle bağlanır, korkuya soğuk bakar."},
	"eastside": {"sev": 1.1, "kor": 0.9, "ac": "Kalabalık ve kapalı: yardım edeni unutmaz, sindireni de."},
	"flats": {"sev": 0.8, "kor": 1.2, "ac": "Sert işçi mahallesi: haraç korkuyla ödenir."},
	"docks": {"sev": 0.6, "kor": 1.5, "ac": "Sendika ve kaçakçı limanı: yalnızca güçlüyü dinler."},
	"goldcoast": {"sev": 0.8, "kor": 0.6, "ac": "Zengin ve çekingen: korkuya polisle, sevgiye şüpheyle karşılık verir."},
	"littleitaly": {"sev": 1.3, "kor": 0.8, "ac": "Sıkı aile bağları: dostluk kolay kazanılmaz ama bir kez kazanılırsa bırakılmaz."},
	"stockyards": {"sev": 0.7, "kor": 1.3, "ac": "Yorgun, yoksul işçiler: ekmek verene minnet, sopa gösterene boyun eğer."},
	"chinatown": {"sev": 1.0, "kor": 0.7, "ac": "Kapalı topluluk: önce saygı, sonra güven; gözdağı ters teper."},
	"pilsen": {"sev": 1.2, "kor": 0.9, "ac": "Kalabalık ve dayanışmacı: yardım edeni unutmaz."},
	"bridgeport": {"sev": 0.9, "kor": 1.2, "ac": "Sendikacı ve demiryolcu: parayı ve gücü anlar."},
	"wicker": {"sev": 1.3, "kor": 0.8, "ac": "Dindar göçmen aileler: kiliseye bağış yapanı sever, sopaya direnir."},
	"gooseisland": {"sev": 0.6, "kor": 1.4, "ac": "Tabakhane işçileri: kaba, yorgun, yalnızca güçten anlar."},
	"rivernorth": {"sev": 0.8, "kor": 1.2, "ac": "Garajcılar ve şoförler: kim parayı öderse onun arabasını sürer."},
	"streeterville": {"sev": 0.9, "kor": 0.8, "ac": "Yeni zenginler: gösterişe hayran, tehdide avukatla karşılık verir."},
	"humboldt": {"sev": 1.2, "kor": 0.8, "ac": "Sakin aileler: iyiliği unutmaz, kabadayılığı ihbar eder."},
	"bucktown": {"sev": 1.1, "kor": 1.1, "ac": "Yoksul ve inatçı: ekmek verene de, korkutana da kulak verir."},
	"oldtown": {"sev": 1.2, "kor": 0.9, "ac": "Birahane kültürü: dost sofrasında kazanılır, kavgayla kaybedilir."},
	"lincolnpark": {"sev": 0.8, "kor": 0.6, "ac": "Kibar zenginler: korkunca polise, sevince bağışa koşar."},
	"logansquare": {"sev": 1.1, "kor": 1.0, "ac": "Kenar mahalle: kimin güçlü olduğunu hızla öğrenir."},
	"ravenswood": {"sev": 0.9, "kor": 1.1, "ac": "Demiryolcular ve bahçıvanlar: sözünü tutana güvenir."},
	"lakeview": {"sev": 1.0, "kor": 0.7, "ac": "Burjuva aileler: itibar her şeydir, rezalet her şeyden kötü."},
	"uptown": {"sev": 1.0, "kor": 1.0, "ac": "Gece hayatı: eğlenceyi getirene alkış, işi bozana kurşun."},
}
const B0 := {
	"hilltop": {"inf": {"tammany": 70.0, "marchetti": 10.0}, "servet": 4, "ilerleme": 40.0, "huzur": 80.0, "tan": 3.0, "sev": 15.0, "kor": 5.0},
	"downtown": {"inf": {"tammany": 55.0, "obrien": 15.0, "marchetti": 10.0}, "servet": 4, "ilerleme": 20.0, "huzur": 70.0, "tan": 8.0, "sev": 20.0, "kor": 10.0},
	"southside": {"inf": {"oyuncu": 25.0, "obrien": 15.0, "marchetti": 15.0}, "servet": 2, "ilerleme": 30.0, "huzur": 60.0, "tan": 55.0, "sev": 60.0, "kor": 10.0},
	"eastside": {"inf": {"obrien": 60.0, "marchetti": 15.0}, "servet": 3, "ilerleme": 50.0, "huzur": 65.0, "tan": 12.0, "sev": 40.0, "kor": 15.0},
	"flats": {"inf": {"marchetti": 65.0, "obrien": 10.0}, "servet": 3, "ilerleme": 10.0, "huzur": 70.0, "tan": 6.0, "sev": 30.0, "kor": 25.0},
	"docks": {"inf": {"marchetti": 45.0, "tammany": 20.0, "obrien": 10.0}, "servet": 4, "ilerleme": 60.0, "huzur": 60.0, "tan": 6.0, "sev": 20.0, "kor": 40.0},
	"goldcoast": {"inf": {"moran": 60.0, "tammany": 20.0}, "servet": 4, "ilerleme": 45.0, "huzur": 75.0, "tan": 3.0, "sev": 15.0, "kor": 8.0},
	"littleitaly": {"inf": {"genna": 62.0, "marchetti": 12.0}, "servet": 3, "ilerleme": 25.0, "huzur": 65.0, "tan": 6.0, "sev": 30.0, "kor": 20.0},
	"stockyards": {"inf": {"obrien": 25.0, "moran": 22.0, "genna": 12.0}, "servet": 3, "ilerleme": 15.0, "huzur": 55.0, "tan": 4.0, "sev": 25.0, "kor": 30.0},
	"chinatown": {"inf": {"tong": 68.0}, "servet": 3, "ilerleme": 30.0, "huzur": 70.0, "tan": 4.0, "sev": 25.0, "kor": 15.0},
	"pilsen": {"inf": {"tong": 28.0, "obrien": 22.0, "tammany": 12.0}, "servet": 2, "ilerleme": 25.0, "huzur": 60.0, "tan": 8.0, "sev": 45.0, "kor": 12.0},
	"bridgeport": {"inf": {"marchetti": 25.0, "tong": 22.0, "genna": 15.0}, "servet": 3, "ilerleme": 20.0, "huzur": 55.0, "tan": 5.0, "sev": 30.0, "kor": 28.0},
	"wicker": {"inf": {"obrien": 30.0, "moran": 15.0}, "servet": 2, "ilerleme": 30.0, "huzur": 65.0, "tan": 3.0, "sev": 30.0, "kor": 12.0},
	"gooseisland": {"inf": {"moran": 25.0, "marchetti": 15.0}, "servet": 3, "ilerleme": 15.0, "huzur": 50.0, "tan": 2.0, "sev": 20.0, "kor": 30.0},
	"rivernorth": {"inf": {"genna": 30.0, "moran": 20.0}, "servet": 3, "ilerleme": 35.0, "huzur": 60.0, "tan": 3.0, "sev": 20.0, "kor": 25.0},
	"streeterville": {"inf": {"tammany": 35.0, "moran": 15.0}, "servet": 4, "ilerleme": 55.0, "huzur": 75.0, "tan": 2.0, "sev": 15.0, "kor": 8.0},
	"humboldt": {"inf": {"obrien": 20.0}, "servet": 2, "ilerleme": 30.0, "huzur": 70.0, "tan": 2.0, "sev": 30.0, "kor": 8.0},
	"bucktown": {"inf": {"obrien": 25.0, "moran": 10.0}, "servet": 2, "ilerleme": 15.0, "huzur": 55.0, "tan": 2.0, "sev": 25.0, "kor": 20.0},
	"oldtown": {"inf": {"moran": 40.0}, "servet": 3, "ilerleme": 30.0, "huzur": 65.0, "tan": 2.0, "sev": 25.0, "kor": 15.0},
	"lincolnpark": {"inf": {"moran": 35.0, "tammany": 20.0}, "servet": 4, "ilerleme": 45.0, "huzur": 80.0, "tan": 1.0, "sev": 15.0, "kor": 5.0},
	"logansquare": {"inf": {"obrien": 15.0}, "servet": 2, "ilerleme": 25.0, "huzur": 70.0, "tan": 1.0, "sev": 25.0, "kor": 8.0},
	"ravenswood": {"inf": {"moran": 15.0}, "servet": 2, "ilerleme": 25.0, "huzur": 65.0, "tan": 1.0, "sev": 25.0, "kor": 12.0},
	"lakeview": {"inf": {"moran": 30.0}, "servet": 3, "ilerleme": 35.0, "huzur": 75.0, "tan": 1.0, "sev": 20.0, "kor": 8.0},
	"uptown": {"inf": {"tammany": 25.0, "genna": 15.0}, "servet": 3, "ilerleme": 40.0, "huzur": 60.0, "tan": 1.0, "sev": 20.0, "kor": 15.0},
}
const TURLER := {
	"esnaf": {"ad": "Esnaf", "gelir": 14, "direnc": 3, "fiyat": 700},
	"eglence": {"ad": "Eğlence yeri", "gelir": 28, "direnc": 5, "fiyat": 1500},
	"luks": {"ad": "Lüks işletme", "gelir": 42, "direnc": 6, "fiyat": 2400},
	"atolye": {"ad": "Atölye / fabrika", "gelir": 22, "direnc": 5, "fiyat": 1100},
	"depo": {"ad": "Depo / liman işi", "gelir": 32, "direnc": 6, "fiyat": 1700},
	"konut": {"ad": "Apartman / pansiyon", "gelir": 11, "direnc": 2, "fiyat": 500},
	"resmi": {"ad": "Resmî kurum", "gelir": 0, "direnc": 99, "fiyat": 0},
}
# Haraç vermeyen, kendini koruyan güçlü sahipler (mafya değil, ama arkası sağlam).
const BAGIMSIZ := [
	["Kıdemli Çavuş Dunne", "savaştan dönmüş, silahlı eski askerlerle çalışıyor"],
	["Kasap Brannigan ailesi", "kalabalık, kavgacı bir aile; herkes birbirini korur"],
	["Liman sendikası", "yüzlerce işçi aynı anda grev ya da kavgaya girer"],
	["Dul Bayan Whitcombe", "belediye meclisinde eşi dostu var, kapısında polis eksik olmaz"],
	["Boksör Cuddy", "eski şampiyon; iki adamıyla birlikte kapıda nöbet tutuyor"],
	["Rahip Moriarty'nin cemaati", "mahalle onların arkasında, kimse kapısına el uzatmaz"],
]
const KURAL := [
	["resmi", ["bank", "courier", "post office", "hospital", "church", "synagogue", "school", "courthouse", "station", "exchange", "customs", "harbor master", "chamber", "stevedore", "precinct", "hiring", "city hall", "social hall"]],
	["luks", ["hotel", "jeweler", "club", "gallery", "mansion", "perfumery", "department", "theater", "cinema", "attorney", "library", "chauffeur", "watchmaker"]],
	["eglence", ["pool", " bar", "sailors", "social", "soda", "boxing", "bath", "diner"]],
	["depo", ["warehouse", "cold storage", "grain", "rail depot", "coal", "ship", "cannery", "fish market", "rope"]],
	["atolye", ["smith", "carpenter", "foundry", "brick", "tool", "sweatshop", "junk", "print", "dentist", "tailor"]],
	["konut", ["tenement", "boarding", "laundry"]],
]
const GOREVLER := {
	"haraclan": {"ad": "Haraç bağla", "is": 60},
	"topla": {"ad": "Haracı topla", "is": 25},
	"koru": {"ad": "Koru", "is": 40},
	"sozlesme": {"ad": "Kirli iş", "is": 0},
}
const IS_AD := {"himaye": "Esnafa himaye sat", "hediye": "Mahalleye ziyafet ver", "gozdagi": "Rakip adamları sindir"}
const IS_BEDEL := {"himaye": "$120 kirli", "hediye": "$200 temiz", "gozdagi": "$150 kirli · ekipte adam gerekir"}
const BEKLEME := {"himaye": 3, "hediye": 3, "gozdagi": 5}
# Silahlar: hasar (vuruş başı), menzil (m), hiz (atış/sn), sarjor (0: yakın dövüş), yenileme (sn), sacilma (radyan), pelet (saçma sayısı), fiyat (kirli $)
const SILAH := {
	"yumruk": {"ad": "Yumruk", "hasar": 12.0, "menzil": 2.3, "hiz": 1.5, "sarjor": 0, "yenileme": 0.0, "sacilma": 0.0, "pelet": 1, "fiyat": 0},
	"bicak": {"ad": "Bıçak", "hasar": 24.0, "menzil": 2.5, "hiz": 1.8, "sarjor": 0, "yenileme": 0.0, "sacilma": 0.0, "pelet": 1, "fiyat": 40},
	"tabanca": {"ad": "Tabanca", "hasar": 18.0, "menzil": 40.0, "hiz": 2.8, "sarjor": 8, "yenileme": 1.6, "sacilma": 0.035, "pelet": 1, "fiyat": 150},
	"pompali": {"ad": "Pompalı", "hasar": 9.0, "menzil": 20.0, "hiz": 1.0, "sarjor": 2, "yenileme": 2.2, "sacilma": 0.12, "pelet": 6, "fiyat": 300},
	"tommy": {"ad": "Tommy Gun", "hasar": 11.0, "menzil": 45.0, "hiz": 9.0, "sarjor": 30, "yenileme": 2.4, "sacilma": 0.07, "pelet": 1, "fiyat": 450},
}
# Aile hiyerarşisi: don > ikinci > danışman > kaptan > asker. Kaptanlar ve askerler ekiplere liderlik eder.
const RUTBE_SIRA := ["don", "ikinci", "danisman", "kaptan", "asker"]
const RUTBE := {
	"marchetti": {"don": "Don", "ikinci": "Underboss", "danisman": "Consigliere", "kaptan": "Capo", "asker": "Soldato"},
	"obrien": {"don": "Patron", "ikinci": "Sağ Kol", "danisman": "Muhasebeci", "kaptan": "Kaptan", "asker": "Külhanbeyi"},
	"tammany": {"don": "Başkan", "ikinci": "Meclis Üyesi", "danisman": "Avukat", "kaptan": "Mahalle Temsilcisi", "asker": "Yardakçı"},
	"moran": {"don": "Elebaşı", "ikinci": "Sağ Kol", "danisman": "Hesapçı", "kaptan": "Kolbaşı", "asker": "Tetikçi"},
	"genna": {"don": "Padrone", "ikinci": "Kardeş", "danisman": "Danışman", "kaptan": "Capo", "asker": "Soldato"},
	"tong": {"don": "Ejder Baş", "ikinci": "Kızıl Sopa", "danisman": "Hekim", "kaptan": "Kolbaşı", "asker": "Mürit"},
}
# Savaştaki güç: hp, silah havuzu, nişan başarısı
const RUTBE_GUC := {
	"don": {"hp": 140.0, "silah": ["tommy"], "isabet": 0.62},
	"ikinci": {"hp": 115.0, "silah": ["tommy", "pompali"], "isabet": 0.58},
	"danisman": {"hp": 80.0, "silah": ["tabanca"], "isabet": 0.55},
	"kaptan": {"hp": 95.0, "silah": ["pompali", "tommy", "tabanca"], "isabet": 0.55},
	"asker": {"hp": 70.0, "silah": ["tabanca", "bicak"], "isabet": 0.5},
}
const ADLAR := {
	"marchetti": [["Vito", "Carlo", "Sal", "Enzo", "Paulie", "Gino", "Rocco", "Nico"], ["Marchetti", "Bruno", "Gallo", "Rizzo", "Conti", "Moretti", "Fontana", "Greco"]],
	"obrien": [["Seamus", "Declan", "Finn", "Patrick", "Liam", "Colm", "Brendan", "Rory"], ["O'Brien", "Doyle", "Keane", "Murphy", "Quinn", "Walsh", "Byrne", "Kelly"]],
	"tammany": [["Walter", "Harold", "Edmund", "Clarence", "Arthur", "Chester", "Lloyd", "Percy"], ["Whitcomb", "Hargrove", "Pembroke", "Ashworth", "Sterling", "Vandermeer", "Crane", "Talbot"]],
	"moran": [["Dennis", "Francis", "Walter", "Owen", "Willie", "Peter", "James", "Eddie"], ["Moran", "Kane", "Reilly", "Sheehan", "Drake", "Banner", "Cullen", "Rourke"]],
	"genna": [["Salvo", "Mimi", "Ciro", "Nunzio", "Turi", "Aldo", "Santo", "Pino"], ["Genna", "Russo", "Lupo", "Sarno", "Pagano", "Bianchi", "Ferrara", "Costa"]],
	"tong": [["Tai", "Jun", "Wei", "Lin", "Hao", "Yat", "Sing", "Bo"], ["Wong", "Lee", "Chen", "Fong", "Lim", "Ho", "Mak", "Cheung"]],
}
# Sabit isimli kadro (KARAKTERLER.md): ilk atamalar buradan; kadro tükenirse rastgele isim.
const KADRO := {
	"marchetti": {"don": ["Vito Marchetti"], "ikinci": ["Carlo Bruno"], "danisman": ["Enzo Conti"], "kaptan": ["Rocco Rizzo", "Paulie Gallo", "Gino Fontana", "Nico Greco"]},
	"obrien": {"don": ["Seamus O'Brien"], "ikinci": ["Declan Doyle"], "danisman": ["Finn Keane"], "kaptan": ["Colm Quinn", "Brendan Byrne", "Rory Kelly", "Liam Walsh"]},
	"tammany": {"don": ["Harold Pembroke"], "ikinci": ["Edmund Ashworth"], "danisman": ["Arthur Sterling"], "kaptan": ["Clarence Vandermeer", "Chester Crane", "Lloyd Talbot", "Percy Whitcomb"]},
	"moran": {"don": ["Dennis Moran"], "ikinci": ["Francis Kane"], "danisman": ["Walter Reilly"], "kaptan": ["Owen Sheehan", "Willie Drake", "Peter Banner", "James Cullen"]},
	"genna": {"don": ["Salvo Genna"], "ikinci": ["Mimi Russo"], "danisman": ["Ciro Lupo"], "kaptan": ["Nunzio Sarno", "Turi Pagano", "Aldo Bianchi", "Santo Ferrara"]},
	"tong": {"don": ["Wong Tai"], "ikinci": ["Lee Jun"], "danisman": ["Chen Wei"], "kaptan": ["Fong Lin", "Lim Hao", "Ho Yat", "Mak Sing"]},
}
const ISIMLER := ["Vinnie", "Moe", "Sully", "Bugsy", "Lenny", "Sal", "Dutch", "Frankie", "Mickey", "Nate", "Ray", "Hank", "Joey", "Tommy", "Lou", "Abe"]

var harita: Node3D
var rng := RandomNumberGenerator.new()
var t := 9 * 60                       # oyun dakikası (gün 0, 09:00)
var temiz := 1500.0:
	set(v):
		_kal_yaz(v - temiz, 0.0)
		temiz = v
var kirli := 0.0:
	set(v):
		_kal_yaz(0.0, v - kirli)
		kirli = v
# Gelir-gider defteri: her kasa hareketi etiketiyle buraya yazılır (kayıtla birlikte saklanır).
var kasa_def: Dictionary = {"ay": {}, "son": []}
var giysi: Dictionary = {}      # kıyafet: yuva -> seçili id (kiyafet.gd)
var oda_mob: Dictionary = {}    # yazıhane mobilyası: yuva -> seçili model id (oda_mobilya.gd)
var kal_et := "Diğer"
var _kal_kapali := false
var bolge := {}                       # id -> durum
var ofke := {"marchetti": 0.0, "obrien": 0.0, "tammany": 0.0, "moran": 0.0, "genna": 0.0, "tong": 0.0}
var adamlar: Array[Dictionary] = []   # {id, ad, yumruk, bicak, zeka, gorev}
var gorevler: Array[Dictionary] = []  # {adam, hedef, gorev, basla, yol, bitis, yolu}
var isy := {}                         # bina indeksi -> {tur, sahip, haracli, birikim, korumaBitis}
var oyuncu_silah := "tabanca"   # elindeki silahın tipi (silahlik.gd senkronlar)
var sil: Dictionary = {}        # silah envanteri (silahlik.gd)
var sil_k: RefCounted
var yet: Dictionary = {}        # beceri ağacı (yetenek.gd)
var yet_k: RefCounted
var aile: Dictionary = {}       # aile kültürü (aile.gd)
var aile_k: RefCounted
var un: Dictionary = {}         # ün eksenleri birikimi (un.gd)
var un_k: RefCounted
var kisi_k: RefCounted
var nuf: Dictionary = {}
var nuf_k: RefCounted
var kotu: Dictionary = {}
var kotu_k: RefCounted
var kaz: Dictionary = {}
var kaz_k: RefCounted
var uyeler: Array = []   # aile üyeleri: {uid, ad, fak, rutbe, durum: aktif|olu, iliski, ev}
var _uid := 0
var _pid := 0
var ziyaret := {}   # bina -> gelen/gidenler günlüğü (görüş altındayken tutulur)
var gozlem := {}    # bina -> {t, n}: son gözlenen kişi sayısı
var muhbir := {"marchetti": 0, "obrien": 0, "tammany": 0, "moran": 0, "genna": 0, "tong": 0}   # aile içi muhbir ağı seviyesi (0-3)
var ajan_sogutma := {}   # aile -> bu zamana kadar yeni sızma denemesi yok
var isl: RefCounted
var zafer: RefCounted
var arac_k: RefCounted
var arac := {"tip": "", "yakit": 0.0, "kullan": false, "ariza": 0, "yol": 0.0}   # araba durumu
var zf := {"kampanya": 0.0, "durust_ay": 0, "hakim_ay": 0}   # zafer yolları ilerlemesi
var son := {}                    # oyun bitti: {tur: zafer|yenilgi, metin}
var arama := 0.0   # polisin seni arama seviyesi (0-100)
var defter: Array[Dictionary] = []    # {t, metin, tur}
var _sayac := 0
var _ev := -1
var acilis := {"daire": false, "calisti": false}   # havaalanı açılışı: dairene vardın mı, çalıştın mı
var profil: Dictionary = {}     # menüden gelen karakter: {ad, yas, koken, aile, gecmis}
var ozet: Dictionary = {}       # profil.gd ozet(): statlar, hp, ücret çarpanı...
var vardiya: Dictionary = {}    # çalışıyorsan: {bina, bitis, ucret}
var kira_borc := 0.0
var mes: Dictionary = {}        # meslek durumu (meslek.gd)
var meslek: RefCounted
var borc: Dictionary = {}       # babanın tefeci borcu {ana, taksit, kacirilan}
var borc_k: RefCounted
var tic_k: RefCounted
var tic: Dictionary = {}          # ticaret durumu (ticaret.gd)
var eml_k: RefCounted
var eml: Dictionary = {}          # emlak piyasası (emlak.gd)
var kc_k: RefCounted
var kc: Dictionary = {}           # kaçak işler (kacak.gd)
var akl: Dictionary = {}        # aklama durumu (aklama.gd)
var aklama_k: RefCounted
var ittifak: Dictionary = {}   # aile -> ittifak bitiş zamanı (rakip.gd)
var gerg: Dictionary = {}       # aileler arası gerginlik/savaş (gerginlik.gd)
var gerginlik: RefCounted
var rakip_k: RefCounted
var fk: Dictionary = {}          # rakip ailelerin kasa/moral durumu (rakip.gd)
var yol: Dictionary = {}        # yükseliş yolları + dönem (yol.gd)
var yol_k: RefCounted
var kart_k: RefCounted
var kis: Dictionary = {}        # kişisel durum: açlık/yorgunluk/stres/sıkıntı/özellikler (kisisel.gd)
var kis_k: RefCounted
var gaz_k: RefCounted
var gaz: Dictionary = {}
var koz_k: RefCounted
var koz: Dictionary = {"sirlar": [], "seq": 1, "arastir": [], "kalkan": {}}
var pazar: Dictionary = {}      # adam bulma mekânlarının günlük adayları (pazar.gd)
var pazar_k: RefCounted
var isler: Dictionary = {}     # kirli işler: günlük teklif tahtası ve sayaçlar (isler.gd)
var isler_k: RefCounted
var kara_k: RefCounted
var kara: Dictionary = {"liste": [], "seq": 1}
var oyuncu_bolge := ""          # oyuncunun bulundugu mahalle (sokak.gd gunceller)
var ic_mekan := -1              # oyuncunun içinde olduğu bina (sokak.gd günceller)
var oyuncu_pos := Vector3.ZERO  # haritadaki konum (sokak.gd günceller)
var firsat: Dictionary = {}     # süreli fırsatlar ve talepler (firsat.gd, ilgi.gd)
var firsat_k: RefCounted
var ilgi_k: RefCounted
const TAHSIL_PAY := 0.2         # kendiliğinden toplayan tahsildarın payı
const TAHSIL_SADAKAT := 55.0
var pol: Dictionary = {}        # polis/bodrum durumu (polis.gd)
var polis: RefCounted
var sabika_k: RefCounted
var miras_k: RefCounted
var mir: Dictionary = {}          # Dedenin Mirası durumu (miras.gd)
var _kesir := 0.0
var hqb := {}   # aile -> karargâh mahallesi (her yeni oyunda karışır)
var dunya := {}   # bu oyunun rastgele dünyası: aile gücü/hırsı, karargâh binaları
var ist := {}     # istihbarat: düşmanlar hakkında bildiklerin, adam görevleri, kayıplar (istihbarat.gd)
var ist_k: RefCounted
var buro := {}    # yazıhane ve uzman kadro (buro.gd)
var buro_k: RefCounted

# Her yeni oyunda aileler farklı mahallelere yerleşir: kimin nerede güçlü olduğu değişir.
# Oyuncunun başladığı Southside sabit kalır.
# Her yeni oyunda dünya baştan kurulur: ailelerin karargâh mahallesi ve binası, bitişik toprakları,
# güçleri/saldırganlıkları, mahallelerin serveti ve huzuru rastgeledir. Hiçbir oyun bir öncekine benzemez.
func _dunyayi_karistir() -> void:
	var r := RandomNumberGenerator.new()
	r.randomize()
	var ids: Array = []
	for id in B0:
		if id != "southside":
			ids.append(id)
	_karistir(ids, r)
	for id in bolge:
		var b: Dictionary = bolge[id]
		b["inf"] = {"oyuncu": b["inf"].get("oyuncu", 0.0)} if id == "southside" else {}
		if id != "southside":
			b["servet"] = clampi(int(b["servet"]) + [-1, 0, 0, 1][r.randi() % 4], 1, 5)
			b["huzur"] = clampf(b["huzur"] + r.randf_range(-12.0, 12.0), 30.0, 90.0)
			b["ilerleme"] = clampf(b["ilerleme"] + r.randf_range(-12.0, 12.0), 5.0, 70.0)
			b["sev"] = clampf(b["sev"] + r.randf_range(-8.0, 8.0), 5.0, 60.0)
			b["kor"] = clampf(b["kor"] + r.randf_range(-8.0, 8.0), 3.0, 50.0)
	# karargâhlar: oyuncunun semtine ve birbirine bitişik olmasın (mümkünse)
	hqb.clear()
	var sahip := {}
	var aileler: Array = NPC.duplicate()
	_karistir(aileler, r)
	for f in aileler:
		var sec := ""
		for id in ids:
			if sahip.has(id) or KOMSU[id].has("southside"):
				continue
			var yakin := false
			for k in KOMSU[id]:
				if sahip.has(k):
					yakin = true
			if not yakin:
				sec = id
				break
		if sec == "":
			for id in ids:
				if not sahip.has(id):
					sec = id
					break
		hqb[f] = sec
		sahip[sec] = f
	# güç ve hırs: kimi aile büyük ve sabırlı, kimi küçük ve kavgacı
	dunya = {"guc": {}, "sal": {}, "hq_bina": {}}
	var hedef := {}
	for f in aileler:
		var g := r.randf_range(0.7, 1.35)
		dunya["guc"][f] = snappedf(g, 0.01)
		dunya["sal"][f] = snappedf(r.randf_range(0.75, 1.3), 0.01)
		FAK[f]["saldirgan"] = snappedf(FAK_SAL0[f] * dunya["sal"][f], 0.01)
		hedef[f] = clampi(int(round(1.0 + g * 2.2 + r.randf_range(-0.5, 0.5))), 2, 5)
		bolge[hqb[f]]["inf"][f] = snappedf(r.randf_range(58.0, 74.0), 1.0)
	# topraklar sırayla, karargâhtan dışa doğru bitişik büyür
	var buyudu := true
	while buyudu:
		buyudu = false
		_karistir(aileler, r)
		for f in aileler:
			var benim: Array = sahip.keys().filter(func(x): return sahip[x] == f)
			if benim.size() >= hedef[f]:
				continue
			var aday: Array = []
			for id in benim:
				for k in KOMSU[id]:
					if k != "southside" and not sahip.has(k) and not aday.has(k):
						aday.append(k)
			if aday.is_empty():
				continue
			var k2: String = aday[r.randi() % aday.size()]
			sahip[k2] = f
			bolge[k2]["inf"][f] = snappedf(r.randf_range(34.0, 55.0), 1.0)
			buyudu = true
	# sınır sızmaları: komşu ailelerin küçük payları; sahipsiz mahallelerde dağınık çeteler
	for id in bolge:
		var komsu_aileler: Array = []
		for k in KOMSU[id]:
			if sahip.has(k) and sahip[k] != sahip.get(id, ""):
				komsu_aileler.append(sahip[k])
		var n := 1 if sahip.has(id) else 2 + r.randi() % 2
		if id == "southside":
			n = 2
		for _q in n:
			var f: String = komsu_aileler[r.randi() % komsu_aileler.size()] if not komsu_aileler.is_empty() and r.randf() < 0.7 else NPC[r.randi() % NPC.size()]
			if not bolge[id]["inf"].has(f):
				bolge[id]["inf"][f] = snappedf(r.randf_range(8.0, 26.0 if not sahip.has(id) else 20.0), 1.0)
	# karargâh binası: mahallenin isimli binalarından rastgele biri
	if harita:
		for f in hqb:
			var adaylar: Array = []
			var yedek: Array = []
			for i in harita.yerler.size():
				var y: Dictionary = harita.yerler[i]
				if y["bolge"] != hqb[f] or y["ad"] == "Home":
					continue
				if y["ozel"]:
					adaylar.append(i)
				elif not String(y["ad"]).begins_with("Dolgu"):
					yedek.append(i)
			var hav: Array = adaylar + yedek.slice(0, 4)
			if not hav.is_empty():
				dunya["hq_bina"][f] = hav[r.randi() % hav.size()]

func _karistir(l: Array, r: RandomNumberGenerator) -> void:
	for i in range(l.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var tmp = l[i]
		l[i] = l[j]
		l[j] = tmp

# Ailenin karargâh binasının harita indeksi (-1: bilinmiyor).
func hq_yer(f: String) -> int:
	return int(dunya.get("hq_bina", {}).get(f, -1))

var tohum := 0

func kur(h: Node3D) -> void:
	harita = h
	rng.randomize()   # her oyun farklı: boş dükkânlar, bağımsızlar, adaylar, olaylar
	tohum = rng.randi() & 0x3fffffff   # oyuna özel tohum: esnaf adları, sakinlerin evleri/işleri, ilanlar (kayıtla saklanır)
	for id in B0:
		var b: Dictionary = B0[id].duplicate(true)
		b["garnizon"] = 0
		b["harac"] = 1
		b["sonIs"] = {}
		b["yatirimAy"] = -99
		bolge[id] = b
	_dunyayi_karistir()
	for i in harita.yerler.size():
		var y: Dictionary = harita.yerler[i]
		if y["ad"] == "Home":
			_ev = i
		if y["ozel"]:
			continue
		var tur := _tur(y["ad"])
		if tur != "resmi":
			isy[i] = {"tur": tur, "sahip": false, "haracli": false, "birikim": 0.0, "korumaBitis": 0}
			if tur in ["esnaf", "eglence", "atolye", "konut"] and rng.randf() < (0.5 if tur == "konut" else 0.3):
				isy[i]["bos"] = true   # boş dükkân ilanı
				isy[i]["devren"] = tur != "konut" and rng.randf() < 0.5   # çalışan iş yeri devren satılık
			elif tur != "konut" and rng.randf() < 0.1:
				var kim: Array = BAGIMSIZ[rng.randi() % BAGIMSIZ.size()]
				isy[i]["bagimsiz"] = {"ad": kim[0], "neden": kim[1], "guc": 55 + rng.randi() % 30, "dost": false}
	isl = load("res://scripts/core/isletme.gd").new(self)
	zafer = load("res://scripts/core/zafer.gd").new(self)
	arac_k = load("res://scripts/core/arac.gd").new(self)
	meslek = load("res://scripts/core/meslek.gd").new(self)
	mes = meslek.yeni()
	borc_k = load("res://scripts/core/borc.gd").new(self)
	borc = borc_k.yeni()
	tic_k = load("res://scripts/core/ticaret.gd").new(self)
	eml_k = load("res://scripts/core/emlak.gd").new(self)
	eml = eml_k.yeni()
	kc_k = load("res://scripts/core/kacak.gd").new(self)
	kc = kc_k.yeni()
	tic = tic_k.yeni()
	aklama_k = load("res://scripts/core/aklama.gd").new(self)
	akl = aklama_k.yeni()
	gerginlik = load("res://scripts/core/gerginlik.gd").new(self)
	rakip_k = load("res://scripts/core/rakip.gd").new(self)
	koz_k = load("res://scripts/core/koz.gd").new(self)
	polis = load("res://scripts/core/polis.gd").new(self)
	sabika_k = load("res://scripts/core/sabika.gd").new(self)
	miras_k = load("res://scripts/core/miras.gd").new(self)
	pol = polis.yeni()
	yol_k = load("res://scripts/core/yol.gd").new(self)
	yol = yol_k.yeni()
	kart_k = load("res://scripts/core/kartlar.gd").new(self)
	yol["sonraki"] = t + rng.randi_range(3, 8) * DAY   # ilk karar kartı rastgele bir günde gelir
	kis_k = load("res://scripts/core/kisisel.gd").new(self)
	kis = kis_k.yeni()
	pazar_k = load("res://scripts/core/pazar.gd").new(self)
	isler_k = load("res://scripts/core/isler.gd").new(self)
	isler = isler_k.yeni()
	firsat_k = load("res://scripts/core/firsat.gd").new(self)
	ilgi_k = load("res://scripts/core/ilgi.gd").new(self)
	firsat = firsat_k.yeni()
	kara_k = load("res://scripts/core/kara.gd").new(self)
	_aileleri_kur()
	_profil_uygula()
	kis_k.baslat()
	yet_k = load("res://scripts/core/yetenek.gd").new(self)
	yet = yet_k.yeni()
	yet_k.baslat()
	aile_k = load("res://scripts/core/aile.gd").new(self)
	aile = aile_k.yeni()
	kisi_k = load("res://scripts/core/kisiler.gd").new(self)
	kisi_k.hazirla()
	nuf_k = load("res://scripts/core/nufuz.gd").new(self)
	nuf = nuf_k.yeni()
	kotu_k = load("res://scripts/core/kotu.gd").new(self)
	kotu = kotu_k.yeni()
	kaz_k = load("res://scripts/core/kazanim.gd").new(self)
	un_k = load("res://scripts/core/un.gd").new(self)
	un = un_k.yeni()
	sil_k = load("res://scripts/core/silahlik.gd").new(self)
	sil_k.baslat()
	gaz_k = load("res://scripts/core/gazete.gd").new(self)
	gaz = gaz_k.yeni()
	gaz_k.baslat()
	ist_k = load("res://scripts/core/istihbarat.gd").new(self)
	ist = ist_k.yeni()
	ist_k.baslat()
	buro_k = load("res://scripts/core/buro.gd").new(self)
	buro = buro_k.yeni()

# Karakter seçimini oyun durumuna işler: para, ev, tanınırlık, aile bağı.
func _profil_uygula() -> void:
	var P := load("res://scripts/core/profil.gd")
	profil = P.al().duplicate()
	profil["aile_ad"] = P.aile_adi(profil)
	FAK["oyuncu"]["ad"] = profil["aile_ad"]
	ozet = P.ozet(profil)
	_kal_kapali = true
	temiz = ozet["temiz"]
	kirli = ozet["kirli"]
	_kal_kapali = false
	var ev_ad: String = ozet["ev_ad"]
	if ev_ad != "":
		for i in harita.yerler.size():
			if harita.yerler[i]["ad"] == ev_ad:
				_ev = i
				break
	if profil["koken"] != "havaalani":
		acilis = {"daire": true, "calisti": true}
	match profil["koken"]:
		"havaalani":
			bolge["southside"]["inf"].erase("oyuncu")
			bolge["southside"]["tan"] = 3.0
			kayit("%s: Havaalanına indin. Cebinde %s, bir de dedenden kalan daire var." % [profil["ad"], para(temiz)], "info")
			kayit("İpucu: H tuşu seni eve götürür. Önce daireye uğra, sonra ne yapacağına sen karar ver.", "info")
		"yerli":
			borc_k.baslat()
			kayit("%s: Southside'da doğdun. Önce adam tut, sonra esnafa git." % profil["ad"], "info")
			kayit("Baban öldü; geriye %s tefeci borcu kaldı (aylık %s taksit, 3 kaçırırsan biter)." % [para(borc["ana"]), para(borc["taksit"])], "warn")
		"aile":
			var f: String = profil["aile"]
			var a: Dictionary = P.AILELER[f]
			var b: Dictionary = bolge[a["bolge"]]
			b["inf"]["oyuncu"] = b["inf"].get("oyuncu", 0.0) + 12.0
			b["tan"] = maxf(b["tan"], 30.0)
			bolge["southside"]["inf"].erase("oyuncu")
			bolge["southside"]["tan"] = 10.0
			ofke[f] = 0.0
			if _ev < 0 or harita.yerler[_ev]["ad"] != ev_ad:
				_ev = _en_yakin_bina(harita.merkez(a["bolge"]))
			kayit("%s: %s'nın adamı olarak başladın. Aylık pay alırsın; semtinde sözün geçer." % [profil["ad"], a["ad"]], "info")
		"gocmen":
			bolge["southside"]["inf"].erase("oyuncu")
			bolge["southside"]["tan"] = 3.0
			kayit("%s: Havaalanına indin. Cebinde %s var, ucuz bir oda tuttun. Önce çalışacak bir iş bul." % [profil["ad"], para(temiz)], "info")
			kayit("İpucu: bir dükkâna/atölyeye yürü, binaya tıkla ve 'Burada çalış' de.", "info")

func _en_yakin_bina(p: Vector3) -> int:
	var en := -1
	var d := 1e9
	for i in harita.yerler.size():
		var q: float = harita.yerler[i]["pos"].distance_squared_to(p)
		if q < d:
			d = q
			en = i
	return en

# Başlangıç noktası: köken ve ev binasına göre, yürünebilir bir yer.
func baslangic_noktasi() -> Vector3:
	var p: Vector3
	if profil.get("koken", "yerli") in ["gocmen", "havaalani"]:
		p = Vector3(262, 0, 272)   # havaalanı apronu (tools/sehir_uret2.py)
	elif _ev >= 0:
		p = harita.yerler[_ev]["pos"]
	else:
		p = harita.merkez("southside")
	if profil.get("koken", "yerli") == "yerli":
		p = harita.merkez("southside")
	return harita.serbest_nokta(p)

# ---------- aile hiyerarşisi ----------
func _aileleri_kur() -> void:
	uyeler.clear()
	fk.clear()
	mir = miras_k.yeni()
	for f in NPC:
		uye_yarat(f, "don")
		uye_yarat(f, "ikinci")
		uye_yarat(f, "danisman")
		for k in 4:
			uye_yarat(f, "kaptan")

func uye_yarat(f: String, rutbe: String) -> Dictionary:
	_uid += 1
	var ad := ""
	var denendi := 0
	for kn in KADRO.get(f, {}).get(rutbe, []):
		if uyeler.filter(func(u): return u["ad"] == kn).is_empty():
			ad = kn
			break
	var sabit: bool = ad != ""
	while not sabit and denendi < 20:
		var a: Array = ADLAR[f]
		ad = "%s %s" % [a[0][rng.randi() % a[0].size()], a[1][rng.randi() % a[1].size()]]
		if uyeler.filter(func(u): return u["ad"] == ad and u["durum"] == "aktif").is_empty():
			break
		denendi += 1
	var u := {"uid": _uid, "ad": ad, "fak": f, "rutbe": rutbe, "durum": "aktif", "iliski": 0, "ev": ""}
	uyeler.append(u)
	return u

func uye(uid: int) -> Dictionary:
	for u in uyeler:
		if u["uid"] == uid:
			return u
	return {}

func uye_ad(u: Dictionary) -> String:
	return "%s %s" % [RUTBE[u["fak"]][u["rutbe"]], u["ad"]]

func uye_rutbe_ad(u: Dictionary) -> String:
	return RUTBE[u["fak"]][u["rutbe"]]

func aile_uyeleri(f: String) -> Array:
	var r: Array = uyeler.filter(func(u): return u["fak"] == f and u["durum"] == "aktif")
	r.sort_custom(func(a, b): return RUTBE_SIRA.find(a["rutbe"]) < RUTBE_SIRA.find(b["rutbe"]))
	return r

func uye_guc(u: Dictionary) -> Dictionary:
	return RUTBE_GUC[u["rutbe"]]

# Boş bir lider lazım: kullanılmayan bir kaptan, yoksa yeni bir asker doğar. Hariç: zaten lider olanların uid'leri.
func lider_bul(f: String, kullanilan: Array) -> Dictionary:
	for u in aile_uyeleri(f):
		if u["rutbe"] == "kaptan" and not kullanilan.has(u["uid"]):
			return u
	return uye_yarat(f, "asker")

func uye_oldu(uid: int, neden: String = "öldürüldü", sessiz: bool = false) -> String:
	var u := uye(uid)
	if u.is_empty() or u["durum"] != "aktif":
		return ""
	u["durum"] = "olu"
	var f: String = u["fak"]
	var yazi := "%s %s." % [uye_ad(u), neden]
	if u["rutbe"] == "don":
		var ik: Array = aile_uyeleri(f).filter(func(x): return x["rutbe"] == "ikinci")
		if not ik.is_empty():
			ik[0]["rutbe"] = "don"
			yazi += " Yeni %s: %s." % [RUTBE[f]["don"], ik[0]["ad"]]
			var kap: Array = aile_uyeleri(f).filter(func(x): return x["rutbe"] == "kaptan")
			if not kap.is_empty():
				kap[0]["rutbe"] = "ikinci"
		else:
			uye_yarat(f, "don")
		for id in bolge:
			if bolge[id]["inf"].has(f):
				bolge[id]["inf"][f] = bolge[id]["inf"][f] * 0.85
		ofke[f] = minf(100.0, ofke[f] + 25.0)
		yazi += " Aile sarsıldı, intikam peşinde!"
	elif u["rutbe"] == "ikinci":
		var kap2: Array = aile_uyeleri(f).filter(func(x): return x["rutbe"] == "kaptan")
		if not kap2.is_empty():
			kap2[0]["rutbe"] = "ikinci"
		ofke[f] = minf(100.0, ofke[f] + 12.0)
	else:
		ofke[f] = minf(100.0, ofke[f] + 4.0)
	if not sessiz:
		kayit(yazi, "warn")
	if gaz_k != null:
		gaz_k.uye_haberi(u, neden)
	degisti.emit()
	return yazi

# ---------- yardımcılar ----------
func _tur(ad: String) -> String:
	var a := ad.to_lower()
	for r in [" vi", " v", " iv", " iii", " ii"]:
		if a.ends_with(r):
			a = a.trim_suffix(r)
			break
	if a.ends_with("hall"):
		return "resmi"
	for k in KURAL:
		for kelime in k[1]:
			if a.contains(kelime):
				return k[0]
	return "esnaf"

func kayit(metin: String, tur: String = "info") -> void:
	defter.append({"t": t, "metin": metin, "tur": tur})
	if defter.size() > 300:
		defter.pop_front()
	mesaj.emit(metin, tur)
	if tur != "info":
		load("res://scripts/core/telemetri.gd").yaz(int(t), tur, metin)
	if gaz_k != null:
		gaz_k.kayittan(metin, tur)

func para(x: float) -> String:
	return "$" + str(int(round(x)))

func harcama(miktar: float, mod: String, et: String = "Harcama") -> bool:
	if mod == "temiz":
		if temiz < miktar:
			return false
		kal_et = et
		temiz -= miktar
		return true
	if kirli + temiz < miktar:
		return false
	var d := minf(kirli, miktar)
	kal_et = et
	kirli -= d
	if miktar - d > 0.0:
		kal_et = et
		temiz -= miktar - d
	return true

# Bir sonraki kasa hareketinin etiketi (gelir-gider defteri için).
func kal(et: String) -> void:
	kal_et = et

func _kal_yaz(dt: float, dk: float) -> void:
	var et := kal_et
	kal_et = "Diğer"
	if _kal_kapali or (absf(dt) < 0.005 and absf(dk) < 0.005):
		return
	var ay_k := str(int(t / (DAY * DAYS_PER_MONTH)))
	var A: Dictionary = kasa_def["ay"]
	if not A.has(ay_k):
		A[ay_k] = {"g": {}, "c": {}}
		if A.size() > 36:
			var ks: Array = A.keys()
			ks.sort_custom(func(a, b): return int(a) < int(b))
			A.erase(ks[0])
	for z in [[dt, 0], [dk, 1]]:
		var v: float = z[0]
		if absf(v) < 0.005:
			continue
		var yon := "g" if v > 0.0 else "c"
		var h: Dictionary = A[ay_k][yon]
		var a: Array = h.get(et, [0.0, 0.0])
		a[z[1]] += absf(v)
		h[et] = a
	if not kasa_def.has("ozet"):
		kasa_def["ozet"] = {"g": {}, "c": {}, "bas": t}
	for z in [[dt, 0], [dk, 1]]:
		var ov: float = z[0]
		if absf(ov) < 0.005:
			continue
		var oh: Dictionary = kasa_def["ozet"]["g" if ov > 0.0 else "c"]
		var oa: Array = oh.get(et, [0.0, 0.0])
		oa[z[1]] += absf(ov)
		oh[et] = oa
	var S: Array = kasa_def["son"]
	if not S.is_empty() and int(S[S.size() - 1][0]) == int(t) and S[S.size() - 1][1] == et:
		S[S.size() - 1][2] += dt
		S[S.size() - 1][3] += dk
	else:
		S.append([int(t), et, dt, dk])
		if S.size() > 150:
			S.pop_front()

# Gün özeti gösterildi: birikim sıfırlanır.
func ozet_sifirla() -> void:
	kasa_def["ozet"] = {"g": {}, "c": {}, "bas": t}

# Aile başı öldü: mirasçı varsa sorulur, yoksa hayat biter.
func ol(neden: String) -> void:
	if not son.is_empty():
		return
	if kisi_k.adaylar().is_empty():
		son = {"tur": "yenilgi", "metin": neden + "\n\n" + kisi_k.ozet_yazi() + "\nMirasçı kalmadı; isim sokaklarda unutuldu."}
	else:
		son = {"tur": "olum", "metin": neden}
	degisti.emit()

func hata(m: String) -> Dictionary:
	return {"ok": false, "msg": m}

func tamam(m: String = "") -> Dictionary:
	return {"ok": true, "msg": m}

func tarih(zaman: int = -1) -> Dictionary:
	var z := t if zaman < 0 else zaman
	var gun := z / DAY
	var ay := gun / DAYS_PER_MONTH
	return {"gun": gun, "saat": (z % DAY) / 60, "dk": z % 60, "ay": ay, "ay_gun": gun % DAYS_PER_MONTH + 1, "yil": ay / 12 + 1, "ay_yil": ay % 12 + 1}

func saat_yazi(zaman: int = -1) -> String:
	var d := tarih(zaman)
	return "%02d:%02d" % [d["saat"], d["dk"]]

# Oyun ayı 10 gün; takvimde her oyun günü 3 gerçek güne denk gelir (gün sayısı saatle akar).
func takvim_gun(zaman: int = -1) -> int:
	var d := tarih(zaman)
	return (int(d["ay_gun"]) - 1) * 3 + 1 + int(d["saat"]) / 8

func tarih_yazi(zaman: int = -1) -> String:
	var d := tarih(zaman)
	return "%d %s %d" % [takvim_gun(zaman), gaz_k.AY_AD[int(d["ay_yil"]) - 1], 1919 + int(d["yil"])]

func mevsim() -> String:
	return ["İlkbahar", "Yaz", "Sonbahar", "Kış"][(tarih()["ay"] % 12) / 3]

# Hava: güne ve mevsime göre deterministik. tur: "acik" | "bulutlu" | "yagmur" | "kar"; orttu 0..1, yog 0..1 (saate göre)
func _hash(x: float) -> float:
	return fposmod(sin(x * 12.9898) * 43758.5453, 1.0)

var hava_zorla := ""   # test

func hava() -> Dictionary:
	if hava_zorla != "":
		return {"tur": hava_zorla, "orttu": 0.9 if hava_zorla != "acik" else 0.25, "yog": 1.0 if hava_zorla in ["yagmur", "kar"] else 0.0}
	var d := tarih()
	var ms: int = (int(d["ay"]) % 12) / 3
	var blok: int = int(d["gun"]) / 2   # hava birkaç gün sürer
	var r := _hash(float(blok) + 0.37)
	var tur := "acik"
	var orttu := 0.12 + 0.2 * _hash(float(blok) + 5.1)
	var yagis: float = [0.25, 0.1, 0.32, 0.0][ms]
	var kar: float = [0.0, 0.0, 0.05, 0.4][ms]
	if r < kar:
		tur = "kar"
		orttu = 0.85
	elif r < kar + yagis:
		tur = "yagmur"
		orttu = 0.9
	elif r < kar + yagis + 0.3:
		tur = "bulutlu"
		orttu = 0.6
	var saat: float = float(d["saat"]) + float(d["dk"]) / 60.0
	var bas: float = 4.0 + 12.0 * _hash(float(d["gun"]) + 9.7)
	var yog := 0.0
	if tur == "yagmur" or tur == "kar":
		yog = clampf(1.0 - absf(saat - (bas + 4.0)) / 5.0, 0.0, 1.0) if _hash(float(blok) + 2.2) > 0.0 else 0.0
		yog = clampf(yog * 1.6, 0.0, 1.0)
	# ilkbahar ve sonbahar sabahlarında sis
	if (ms == 0 or ms == 2) and (tur == "acik" or tur == "bulutlu") and _hash(float(blok) + 7.7) < 0.4 and saat > 4.0 and saat < 11.0:
		tur = "sis"
		orttu = 0.7
		yog = clampf(1.0 - absf(saat - 7.0) / 4.0, 0.0, 1.0)
	return {"tur": tur, "orttu": orttu, "yog": yog, "firtina": tur == "yagmur" and _hash(float(blok) + 3.3) < 0.35}

# ---------- mahalle okuma ----------
func hakim_of(id: String) -> String:
	var inf: Dictionary = bolge[id]["inf"]
	var en := ""
	var bv := HAKIM_ESIK - 1e-9
	for f in FAK:
		if inf.get(f, 0.0) > bv:
			bv = inf[f]
			en = f
	return en

func hakim_ad(f: String) -> String:
	return FAK[f]["ad"] if f != "" else "Sahipsiz"

func etki(b: Dictionary, id: String) -> Dictionary:
	return {"s": clampf(KARAKTER[id]["sev"] * b["sev"] / 100.0, 0.0, 1.5), "k": clampf(KARAKTER[id]["kor"] * b["kor"] / 100.0, 0.0, 1.5)}

func erisim(id: String) -> bool:
	if _ev >= 0 and harita.yerler[_ev]["bolge"] == id:
		return true   # yaşadığın mahallede her zaman iş yapabilirsin
	if bolge[id]["inf"].get("oyuncu", 0.0) >= 15.0:
		return true
	for k in KOMSU[id]:
		if hakim_of(k) == "oyuncu":
			return true
	return false

func kudret(f: String) -> float:
	var k := 2.0
	for id in bolge:
		if hakim_of(id) == f:
			k += bolge[id]["servet"]
	return k

func oyuncu_bolgeleri() -> Array:
	return bolge.keys().filter(func(id): return hakim_of(id) == "oyuncu")

func add_inf(b: Dictionary, f: String, d: float) -> void:
	var inf: Dictionary = b["inf"]
	inf[f] = clampf(inf.get(f, 0.0) + d, 0.0, 100.0)
	var top := 0.0
	for k in inf:
		top += inf[k]
	if top > 100.0:
		var digerleri: float = top - inf[f]
		var k2: float = (100.0 - inf[f]) / digerleri if digerleri > 0.0 else 0.0
		for o in inf.keys():
			if o != f:
				inf[o] *= k2
	for k in inf.keys():
		if inf[k] < 0.05:
			inf.erase(k)

func _hakim_degisti(id: String, onceki: String) -> void:
	var yeni := hakim_of(id)
	if yeni == onceki:
		return
	var ad: String = harita.bolgeler[id]["ad"]
	if yeni == "oyuncu":
		kayit("%s artık senin. Mahallenin hakimisin." % ad, "good")
	elif onceki == "oyuncu":
		kayit("%s'ı kaybettin: artık %s hakim." % [ad, hakim_ad(yeni)], "bad")
	elif yeni != "":
		kayit("%s: %s mahalleyi %s aldı." % [ad, hakim_ad(yeni), hakim_ad(onceki) if onceki != "" else "sahipsizlikten"], "info")
	else:
		kayit("%s sahipsiz kaldı: %s nüfuzunu yitirdi." % [ad, hakim_ad(onceki)], "info")

func _nufuz(id: String, miktar: float) -> void:
	var b: Dictionary = bolge[id]
	var onceki := hakim_of(id)
	add_inf(b, "oyuncu", miktar * (1.0 - b["inf"].get("oyuncu", 0.0) / 120.0))
	_hakim_degisti(id, onceki)

func hakim_icin_kalan(id: String) -> float:
	var inf: Dictionary = bolge[id]["inf"]
	var en := 0.0
	for f in inf:
		if f != "oyuncu":
			en = maxf(en, inf[f])
	return maxf(HAKIM_ESIK, en + 0.1) - inf.get("oyuncu", 0.0)

# ---------- ekip / adamlar ----------
func _yeni_adam() -> Dictionary:
	var kullanilan := adamlar.map(func(a): return a["ad"])
	var ad: String = ISIMLER[rng.randi() % ISIMLER.size()]
	for i in 40:
		if not kullanilan.has(ad):
			break
		ad = ISIMLER[(ISIMLER.find(ad) + 1) % ISIMLER.size()]
	_sayac += 1
	var yeni := {"id": _sayac, "ad": ad, "yumruk": 20 + rng.randi() % 55, "bicak": 20 + rng.randi() % 55, "zeka": 20 + rng.randi() % 55, "acimasiz": 15 + rng.randi() % 70, "gorev": "", "silah": ["bicak", "bicak", "tabanca"][rng.randi() % 3]}
	sabika_k.uret(yeni)
	return yeni

func beceri(a: Dictionary) -> int:
	return int(round(0.5 * a["yumruk"] + 0.3 * a["bicak"] + 0.2 * a["zeka"]))

# Korkutuculuk: yumruk, bıçak ve merhametsizlik. Haraç toplarken alınan pay buna bağlı (x0.7 .. x1.4).
func korku_gucu(a: Dictionary) -> int:
	return int(round(0.4 * a["yumruk"] + 0.3 * a["bicak"] + 0.3 * a.get("acimasiz", 50)))

# Haraç tahsilatında adamın her özelliğinin ayrı etkisi var:
#  korkutuculuk (yumruk+bıçak+merhametsizlik) -> alınan pay; zekâ -> defteri okur, pay artar, iz bırakmaz;
#  yumruk/bıçak -> direnişi kırar; sadakat düşükse cebe atar; merhametsiz mahalleyi soğutur; aranan adam polisi çeker.
func tahsil_carpani(a: Dictionary) -> float:
	return 1.0 + (korku_gucu(a) - 50) / 100.0 * 0.6 + (a["zeka"] - 50) / 100.0 * 0.4

func zimmet_orani(a: Dictionary) -> float:
	return clampf((50.0 - a.get("sadakat", 60)) / 100.0 * 0.5, 0.0, 0.25)

func direnis_sansi(a: Dictionary, bid: String, b: Dictionary) -> float:
	return clampf(0.25 - 0.3 * etki(b, bid)["k"] - 0.002 * a["yumruk"] - 0.001 * a["bicak"], 0.02, 0.4)

func a_sad(a: Dictionary) -> float:
	return float(a.get("sadakat", 60))

func adam_tut() -> Dictionary:
	if adamlar.size() >= EKIP_MAX:
		return hata("Ekip en fazla %d kişi olabilir." % EKIP_MAX)
	var fiyat: int = int(round(EKIP_FIYAT * (1.0 + aile_k.etki("adam_maliyet"))))
	if not harcama(fiyat, "kirli", "Adam tutma"):
		return hata("Para yetmiyor ($%d)." % fiyat)
	var a := _yeni_adam()
	adamlar.append(a)
	kayit("Ekibe %s katıldı (%d adam). Ayda $%d.%s" % [a["ad"], adamlar.size(), EKIP_MAAS, sabika_k.katilma_notu(a)], "info" if a.get("sabika", 0) < 2 else "warn")
	degisti.emit()
	return tamam()

func adam_cikar(id: int) -> Dictionary:
	for i in adamlar.size():
		if adamlar[i]["id"] == id:
			if adamlar[i]["gorev"] != "":
				return hata("Görevdeki adam çıkarılamaz.")
			kayit("%s ekipten ayrıldı." % adamlar[i]["ad"], "info")
			adamlar.remove_at(i)
			degisti.emit()
			return tamam()
	return hata("Adam bulunamadı.")

func adam_bul(id: int) -> Dictionary:
	for a in adamlar:
		if a["id"] == id:
			return a
	return {}

# Çatışmadaki gücün: sen + boştaki adamlar (becerisine göre).
func guc() -> float:
	var p: float = ozet.get("guc_carpan", 1.0) * (1.0 + 0.2 * kis_k.oz("dovus"))
	for a in bos_adamlar():
		p += 1.0 + beceri(a) / 60.0
	return p * kis_k.form()

# Bağımsız güçlü sahiple dostluk: haraç yok, ama mahalle seni sever ve nüfuz artar.
func dostluk_kur(i: int) -> Dictionary:
	var r: Dictionary = isy.get(i, {})
	if not r.has("bagimsiz") or r["bagimsiz"].get("dost", false):
		return hata("Burada dostluk kurulacak biri yok.")
	var f: int = int(r["bagimsiz"]["guc"]) * 8
	if not harcama(f, "temiz", "Dostluk"):
		return hata("Temiz para yetmiyor (%s)." % para(f))
	r["bagimsiz"]["dost"] = true
	var b: Dictionary = bolge[harita.yerler[i]["bolge"]]
	b["sev"] = clampf(b["sev"] + 4.0, 0, 100)
	_nufuz(harita.yerler[i]["bolge"], 2.0)
	kayit("%s ile el sıkıştın: haraç yok, ama sana dokunmayacak, mahallede sözün geçiyor (%s)." % [r["bagimsiz"]["ad"], para(f)], "good")
	degisti.emit()
	return tamam()

func yarala(a: Dictionary, gun: int) -> void:
	a["gorev"] = "tutuklu"
	gorevler.append({"adam": a["id"], "hedef": -1, "gorev": "tutuklu", "yarali": true, "basla": t, "yol": 0, "bitis": t + gun * DAY, "yolu": PackedVector3Array()})

# Silah ver: adam_id 0 = sen. Yeni silahın fiyatı kirli paradan düşer (eskisi geri satılmaz).
func silah_ver(adam_id: int, silah: String) -> Dictionary:
	if adam_id == 0:
		return sil_k.al(silah)
	var mevcut: String = oyuncu_silah if adam_id == 0 else adam_bul(adam_id).get("silah", "yumruk")
	if mevcut == silah:
		return hata("Zaten bu silahı taşıyor.")
	if not harcama(SILAH[silah]["fiyat"], "kirli", "Silah"):
		return hata("Kirli para yetmiyor ($%d)." % SILAH[silah]["fiyat"])
	if adam_id == 0:
		oyuncu_silah = silah
	else:
		adam_bul(adam_id)["silah"] = silah
	kayit("%s artık %s taşıyor." % ["Sen" if adam_id == 0 else adam_bul(adam_id)["ad"], SILAH[silah]["ad"]], "info")
	degisti.emit()
	return tamam()

# Adamın şu anki durumunu insan diliyle anlatır (Adamlar paneli için).
func gorev_durum(a: Dictionary) -> String:
	if a["gorev"] == "":
		return "Yanında, emrine hazır"
	if a["gorev"] == "ticaret":
		return "Dağıtım hattında şoför (mal taşıyor)"
	if a["gorev"] in ["op", "kayip"]:
		return ist_k.durum_yazi(a)
	for g in gorevler:
		if g["adam"] != a["id"] and not (g["gorev"] == "sozlesme" and a["id"] in g.get("adamlar", [])):
			continue
		var kalan: int = maxi(1, int(ceil((g["bitis"] - t) / 60.0)))
		if g["gorev"] == "tutuklu":
			if g.get("yarali", false):
				return "Yaralı, iyileşiyor (~%d saat) — savaşa katılamaz" % kalan
			return "Karakolda tutuklu (~%d gün) — dosyan kabardığı için polis yakaladı" % maxi(1, int(ceil(kalan / 24.0)))
		if g["gorev"] == "sozlesme":
			return "Kirli işte (~%d saat sonra döner)" % kalan
		var yer: String = harita.yerler[g["hedef"]]["ad"] if g["hedef"] >= 0 and g["hedef"] < harita.yerler.size() else "?"
		var yolda: bool = t < g["basla"] + g["yol"]
		var is_ad: String = {"haraclan": "haraç bağlıyor", "topla": "haracı topluyor", "koru": "orayı koruyor"}.get(g["gorev"], "çalışıyor")
		if yolda:
			return "Yolda → %s (%s) · ~%d saat sonra işi biter" % [yer, is_ad, kalan]
		return "%s: %s · ~%d saat sonra döner" % [yer, is_ad, kalan]
	return "Görevde"

func bos_adamlar() -> Array:
	return adamlar.filter(func(a): return a["gorev"] == "")

func _adam_sec(gorev: String, id: int) -> Dictionary:
	if id > 0:
		var a := adam_bul(id)
		return a if not a.is_empty() and a["gorev"] == "" else {}
	var en := {}
	var en_p := -1e9
	for a in bos_adamlar():
		var p: float = beceri(a) - maxf(0.0, a["bicak"] - a["yumruk"] - 20.0) if gorev == "haraclan" else (a["yumruk"] if gorev == "koru" else int(korku_gucu(a) * tahsil_carpani(a)))
		if p > en_p:
			en_p = p
			en = a
	return en

# ---------- iş yeri ----------
func haftalik(i: int) -> int:
	if isy[i].get("bos", false):
		return 0
	var y: Dictionary = harita.yerler[i]
	var tt: Dictionary = TURLER[isy[i]["tur"]]
	var b: Dictionary = bolge[y["bolge"]]
	return int(round(tt["gelir"] * (0.5 + 0.25 * b["servet"]) * (0.6 + 0.4 * b["huzur"] / 100.0) * (0.6 if tezgah(i) else 1.0)))

# İşletmenin sahibi (esnaf): mahallenin ad/soyadlarından, binaya göre sabit; kayda yazılır.
func esnaf_ad(i: int) -> String:
	if not isy.has(i):
		return ""
	var r: Dictionary = isy[i]
	if r.get("sahip", false):
		return profil.get("ad", "Sen")
	if r.has("esnaf"):
		return r["esnaf"]
	var st: Dictionary = preload("res://scripts/core/mahalle_stil.gd").al(harita.yerler[i]["bolge"])
	var adlar: Array = st["ad"] if not (st["ad"] as Array).is_empty() else ["Tom", "Frank", "Sal", "Joe", "Sam", "Max", "Ray", "Walt", "Mary", "Rose", "Ida", "Edna"]
	var soylar: Array = st["soy"] if not (st["soy"] as Array).is_empty() else ["Moran", "Rossi", "Cohen", "Walsh", "Novak", "Keller", "Byrne", "Hayes", "Doyle", "Grady"]
	var h: int = absi(hash("esnaf%d" % i if tohum == 0 else "esnaf%d_%d" % [i, tohum]))
	r["esnaf"] = "%s %s" % [adlar[h % adlar.size()], soylar[(h / 97) % soylar.size()]]
	return r["esnaf"]

func kontrol(i: int) -> String:
	if not isy.has(i):
		return ""
	var r: Dictionary = isy[i]
	if r.get("bos", false):
		return ""
	if r["sahip"]:
		return "sahip"
	if r["haracli"]:
		return "haraci"
	if r.has("bagimsiz"):
		return "bagimsiz"   # mahalle kimin olursa olsun kimseye haraç ödemez
	return hakim_of(harita.yerler[i]["bolge"])

func tur_ad(i: int) -> String:
	return TURLER[isy[i]["tur"]]["ad"] if isy.has(i) else ("Özel yer" if harita.yerler[i]["ozel"] else "Resmî kurum")

# Küçük tezgâh: dükkân kurmanın en ucuz yolu (seyyar tezgâh, ayakkabı tamircisi...).
func tezgah(i: int) -> bool:
	var a: String = harita.yerler[i]["ad"].to_lower()
	for k in ["produce stand", "pushcart", "cobbler", "shoe repair"]:
		if a.contains(k):
			return true
	return false

# Ilan fiyati: bolge servetine (ve binaya ozgu +-15%) gore; ev ayri taban fiyat.
func ilan_fiyat(i: int) -> int:
	var r: Dictionary = isy[i]
	var taban: float = 900.0 if r["tur"] == "konut" else float(TURLER[r["tur"]]["fiyat"])
	var sv: float = bolge[harita.yerler[i]["bolge"]]["servet"]
	var oynak: float = 0.85 + float((i * 37) % 31) / 100.0
	return int(round(taban * (0.5 + 0.25 * sv) * 0.6 * oynak * (0.5 if tezgah(i) else 1.0) * gaz_k.fiyat_k(i, harita.yerler[i]["bolge"]) * eml_k.endeks(harita.yerler[i]["bolge"])))

# Mahalle özeti (hover bilgisi): kimin kaç işyeri var.
func bolge_ozet(id: String) -> Dictionary:
	var d := {"toplam": 0, "sen": 0, "haraci": 0, "esnaf": 0, "konut": 0, "ilan": 0, "diger": {}, "sahipsiz": 0, "bagimsiz": 0}
	for i in isy:
		if harita.yerler[i]["bolge"] != id:
			continue
		var r: Dictionary = isy[i]
		d["toplam"] += 1
		if r["tur"] == "esnaf":
			d["esnaf"] += 1
		if r["tur"] == "konut":
			d["konut"] += 1
		if r.get("bos", false) and r.get("elde", "") == "":
			d["ilan"] += 1
			continue
		var k: String = kontrol(i)
		if k == "sahip":
			d["sen"] += 1
		elif k == "haraci":
			d["haraci"] += 1
		elif k == "bagimsiz":
			d["bagimsiz"] += 1
		elif k != "" and FAK.has(k):
			d["diger"][k] = int(d["diger"].get(k, 0)) + 1
		else:
			d["sahipsiz"] += 1
	return d

func ilan_kira(i: int) -> int:
	return maxi(3, int(round(ilan_fiyat(i) * 0.012)))

# Donusum: tur -> [taban maliyet, gun]
const KURULUM := {
	"esnaf": [250, 4], "eglence": [600, 8], "atolye": [450, 6],
	"depo": [700, 9], "luks": [1200, 14], "konut": [200, 3],
}

func kurulum_maliyet(i: int, tur: String) -> int:
	var sv: float = bolge[harita.yerler[i]["bolge"]]["servet"]
	return int(round(KURULUM[tur][0] * (0.7 + 0.15 * sv)))

# Çalışan iş yerinin devir bedeli: boş dükkândan pahalı (müşteri, mal ve ad hakkı dahil).
func devren_fiyat(i: int) -> int:
	return int(round(ilan_fiyat(i) * 1.6))

func bos_edin(i: int, mod: String) -> Dictionary:
	var r: Dictionary = isy.get(i, {})
	if r.is_empty() or not r.get("bos", false):
		return hata("Bu yer ilanda değil.")
	if r.get("elde", "") != "":
		return hata("Burası zaten senin elinde.")
	if not erisim(harita.yerler[i]["bolge"]):
		return hata("Bu mahallede henüz ayağın yok.")
	var devren: bool = r.get("devren", false)
	if devren and mod != "mulk":
		return hata("Devren satılık iş yeri kiralanmaz; devralınır.")
	var f: int = ilan_fiyat(i) if mod == "mulk" else ilan_kira(i) * 2
	if devren:
		f = devren_fiyat(i)
	if not harcama(f, "temiz", "Dükkân kira/satın alma"):
		return hata("Temiz para yetmiyor (%s)." % para(f))
	if mod == "mulk":
		r["alis"] = f
		eml_k.alim(harita.yerler[i]["bolge"])
	if devren:
		# çalışan iş yeri: kurulum beklemeden olduğu gibi devralınır
		r["bos"] = false
		r["devren"] = false
		r["sahip"] = true
		r["haracli"] = false
		r["birikim"] = 0.0
		r["kira_mi"] = false
		r["elde"] = ""
		r["kurulum"] = {}
		isl.baslat(i)
		_nufuz(harita.yerler[i]["bolge"], 2.0)
		kayit("%s: işyerini devraldın (%s). %s olarak çalışıyor." % [harita.yerler[i]["ad"], para(f), TURLER[r["tur"]]["ad"]], "good")
		degisti.emit()
		return tamam()
	r["elde"] = mod
	r["kira_son"] = t / DAY
	r["kira_gecik"] = 0
	_nufuz(harita.yerler[i]["bolge"], 2.0)
	kayit("%s: %s (%s)." % [harita.yerler[i]["ad"], "mülkü satın aldın" if mod == "mulk" else "dükkânı kiraladın (ilk 2 hafta peşin)", para(f)], "good")
	degisti.emit()
	return tamam()

func birak(i: int) -> Dictionary:
	var r: Dictionary = isy.get(i, {})
	if r.get("elde", "") != "kira" or not r.get("kurulum", {}).is_empty():
		return hata("Bırakılamaz.")
	r["elde"] = ""
	kayit("%s kirasını bıraktın." % harita.yerler[i]["ad"], "info")
	degisti.emit()
	return tamam()

func donustur(i: int, tur: String) -> Dictionary:
	var r: Dictionary = isy.get(i, {})
	if r.is_empty() or not r.get("bos", false) or r.get("elde", "") == "":
		return hata("Önce yeri kirala ya da satın al.")
	if not r.get("kurulum", {}).is_empty():
		return hata("Kurulum zaten sürüyor.")
	if not KURULUM.has(tur):
		return hata("Bu işe çevrilemez.")
	if tur == "luks" and yol_k.sicil_kirli() and yol_k.puan("kanun") < 20.0:
		return hata("Ruhsat çıkmıyor: sicilin kirli. Önce yasal yolda itibar kazan.")
	var f := kurulum_maliyet(i, tur)
	if not harcama(f, "temiz", "Dükkân dönüşümü"):
		return hata("Temiz para yetmiyor (%s)." % para(f))
	r["kurulum"] = {"tur": tur, "bitis": t + KURULUM[tur][1] * DAY}
	kayit("%s: %s kurulumu başladı (%d gün, %s)." % [harita.yerler[i]["ad"], TURLER[tur]["ad"], KURULUM[tur][1], para(f)], "info")
	degisti.emit()
	return tamam()

func _kira_gun(i: int, r: Dictionary) -> void:
	var g: int = t / DAY
	if g - int(r.get("kira_son", g)) < 7:
		return
	r["kira_son"] = g
	var k := ilan_kira(i)
	if harcama(k, "temiz", "Dükkân kirası · " + str(harita.yerler[i]["ad"])):
		r["kira_gecik"] = 0
		return
	r["kira_gecik"] = int(r.get("kira_gecik", 0)) + 1
	if r["kira_gecik"] >= 2:
		r["sahip"] = false
		r["bos"] = true
		r["elde"] = ""
		r["kira_mi"] = false
		r["kurulum"] = {}
		r["haracli"] = false
		kayit("%s: kira iki hafta ödenmedi, ev sahibi seni çıkardı." % harita.yerler[i]["ad"], "bad")
	else:
		kayit("%s: kira ödenemedi (%s). Bir hafta daha tolerans var." % [harita.yerler[i]["ad"], para(k)], "warn")

func _bos_gun(i: int, r: Dictionary) -> void:
	if r.get("elde", "") == "kira":
		_kira_gun(i, r)
		if not r.get("bos", false) or r.get("elde", "") == "":
			return
	var ku: Dictionary = r.get("kurulum", {})
	if ku.is_empty() or t < ku["bitis"]:
		return
	r["tur"] = ku["tur"]
	r["bos"] = false
	r["sahip"] = true
	r["haracli"] = false
	r["birikim"] = 0.0
	r["kira_mi"] = r["elde"] == "kira"
	r["elde"] = ""
	r["kurulum"] = {}
	isl.baslat(i)
	kayit("%s hazır: %s olarak açıldı." % [harita.yerler[i]["ad"], TURLER[r["tur"]]["ad"]], "good")

func fiyat(i: int) -> int:
	if isy[i].get("bos", false):
		return ilan_fiyat(i)
	var b: String = harita.yerler[i]["bolge"]
	var k: float = (0.7 + 0.1 * float(bolge[b]["servet"])) * eml_k.endeks(b)
	if tezgah(i):
		return int(round(300 * k))
	return int(round(TURLER[isy[i]["tur"]]["fiyat"] * k))

# Gidişatından türeyen yol adı (menüde seçilmez; kararlarınla belli olur).
func yol_adi() -> String:
	var sahip := 0
	var haracli := 0
	for i in isy:
		if isy[i]["sahip"]:
			sahip += 1
		elif isy[i]["haracli"]:
			haracli += 1
	if haracli > 0 or yol_k.kotu() >= 25.0:
		return "Suç yolu"
	if sahip >= 3 or float(tic.get("kar", 0.0)) >= 150.0:
		return "Tüccar"
	if sahip >= 1:
		return "İşletmeci"
	if not adamlar.is_empty() or acilis["calisti"]:
		return "Mahalle adamı"
	return "Yolun belli değil"

func yol_dakika(i: int) -> Dictionary:
	var a: Vector3 = harita.yerler[_ev]["pos"] if _ev >= 0 else Vector3.ZERO
	var yol: PackedVector3Array = harita.yol_bul(a, harita.yerler[i]["pos"])
	var uz := 0.0
	for k in range(1, yol.size()):
		uz += yol[k - 1].distance_to(yol[k])
	return {"dk": maxi(5, int(round(uz / WALK))), "yol": yol}

func gorev_ver(i: int, gorev: String, adam_id: int = 0) -> Dictionary:
	if not isy.has(i):
		return hata("Bu yer iş yeri değil.")
	var r: Dictionary = isy[i]
	var y: Dictionary = harita.yerler[i]
	var G: Dictionary = GOREVLER[gorev]
	if r.get("bos", false):
		return hata("Boş dükkân: haraç alınacak kimse yok.")
	if not erisim(y["bolge"]):
		return hata("%s'da henüz ayağın yok: önce komşu bir mahalleye hakim ol." % harita.bolgeler[y["bolge"]]["ad"])
	var k := kontrol(i)
	if gorev == "haraclan" and r.has("bagimsiz") and not r["bagimsiz"].get("dost", false):
		pass   # denenebilir ama çok riskli (bkz. _coz)
	if gorev == "haraclan" and r.get("bagimsiz", {}).get("dost", false):
		return hata("%s seninle dost; haraç vermez ama sana dokunmaz." % r["bagimsiz"]["ad"])
	if gorev == "haraclan" and (k == "haraci" or k == "sahip"):
		return hata("Bu yer zaten senin.")
	if gorev == "topla" and k != "haraci":
		return hata("Toplanacak haraç yok.")
	if gorev == "topla" and r["birikim"] < 1.0:
		return hata("Henüz biriken para yok.")
	if gorev == "koru" and k != "haraci" and k != "sahip":
		return hata("Önce haraç bağla ya da satın al.")
	for g in gorevler:
		if g["hedef"] == i:
			return hata("Bu yere zaten bir adam gidiyor.")
	var adam := _adam_sec(gorev, adam_id)
	if adam.is_empty():
		return hata("Boşta adam yok." if adamlar.size() > 0 else "Ekibinde adam yok. Önce adam tut.")
	var yd := yol_dakika(i)
	adam["gorev"] = gorev
	gorevler.append({"adam": adam["id"], "hedef": i, "gorev": gorev, "basla": t, "yol": yd["dk"], "bitis": t + yd["dk"] + G["is"], "yolu": yd["yol"]})
	kayit("%s %s'a gidiyor: %s (~%d dk)." % [adam["ad"], y["ad"], G["ad"].to_lower(), yd["dk"] + G["is"]], "info")
	degisti.emit()
	return tamam()

func gorev_gor_var(i: int) -> bool:
	for g in gorevler:
		if g["hedef"] == i:
			return true
	return false

# ---------- çalışma ----------
const VARDIYA_DK := 480

func ucret(i: int) -> int:
	var tur: Dictionary = TURLER[isy[i]["tur"]]
	return int(round((4.0 + tur["gelir"] * 0.25) * ozet.get("ucret_carpan", 1.0)))

func calis(i: int) -> Dictionary:
	if not isy.has(i) or isy[i]["sahip"]:
		return hata("Burada çalışamazsın.")
	if not vardiya.is_empty():
		return hata("Zaten çalışıyorsun.")
	var beden: String = kis_k.calisma_engeli()
	if beden != "":
		return hata(beden)
	acilis["calisti"] = true
	vardiya = {"bina": i, "bitis": t + VARDIYA_DK, "ucret": ucret(i)}
	kayit("%s'te mesai başladı (8 saat, %s)." % [harita.yerler[i]["ad"], para(vardiya["ucret"])], "info")
	return tamam("Mesaiye başladın. 8 saat sonra ücretini alırsın.")

func mesai_birak() -> void:
	if vardiya.is_empty():
		return
	kayit("Mesaiyi yarıda bıraktın; ücret yok.", "warn")
	vardiya = {}

func satin_al(i: int) -> Dictionary:
	if not isy.has(i):
		return hata("Bu yer iş yeri değil.")
	var y: Dictionary = harita.yerler[i]
	var r: Dictionary = isy[i]
	if not erisim(y["bolge"]):
		return hata("Bu mahallede henüz ayağın yok.")
	if r["sahip"]:
		return hata("Zaten senin.")
	if r.get("bos", false):
		return hata("İlandaki yeri ilan panelinden kirala ya da satın al.")
	if r["tur"] in ["luks", "resmi"] and yol_k.sicil_kirli() and yol_k.puan("kanun") < 20.0:
		return hata("Ruhsat çıkmıyor: sicilin kirli, kimse bu işe imza atmaz. Önce yasal yolda itibar kazan.")
	var f := fiyat(i)
	if not harcama(f, "temiz", "Dükkân satın alma"):
		return hata("Temiz para yetmiyor (%s)." % para(f))
	r["sahip"] = true
	r["bos"] = false
	r["haracli"] = false
	r["birikim"] = 0.0
	r.erase("bagimsiz")   # eski sahip devretti
	r["alis"] = f
	eml_k.alim(y["bolge"])
	isl.baslat(i)
	_nufuz(y["bolge"], 4.0)
	kayit("%s'ı satın aldın (%s). Haftalık meşru gelir akacak." % [y["ad"], para(f)], "good")
	degisti.emit()
	return tamam()

func _coz(g: Dictionary) -> void:
	var adam := adam_bul(g["adam"])
	var i: int = g["hedef"]
	if adam.is_empty() or not isy.has(i):
		return
	adam["gorev"] = ""
	if g["gorev"] == "haraclan" or g["gorev"] == "topla":
		arama = minf(100.0, arama + 4.0)
	var r: Dictionary = isy[i]
	var y: Dictionary = harita.yerler[i]
	var bid: String = y["bolge"]
	var b: Dictionary = bolge[bid]
	var ad: String = y["ad"]
	var T: Dictionary = TURLER[r["tur"]]
	if g["gorev"] == "haraclan":
		var hk := hakim_of(bid)
		var rakip := hk if hk != "" and hk != "oyuncu" else ""
		var need: int = T["direnc"] * 10
		var bag: Dictionary = r.get("bagimsiz", {})
		if not bag.is_empty():
			need = int(bag["guc"])
		var e := etki(b, bid)
		var pw: float = clampf(0.38 + (beceri(adam) - need) / 60.0 + 0.15 * e["k"] + 0.1 * e["s"] - (0.05 if b["huzur"] > 80 else 0.0) + yol_k.harac_sans(), 0.08, 0.95) * kis_k.form()
		if not bag.is_empty():
			pw = minf(pw, 0.2)
		if not bag.is_empty() and rng.randf() >= pw:
			# bağımsız sahibe saldırı: adam dayak yer, arama artar, mahalle seni ayıplar
			yarala(adam, 2 + rng.randi() % 3)
			arama = minf(100.0, arama + 3.0)
			b["sev"] = clampf(b["sev"] - 3.0, 0, 100)
			kayit("%s: %s, %s. %s ağır dayak yedi, birkaç gün yatacak." % [ad, bag["ad"], bag["neden"], adam["ad"]], "bad")
		elif not bag.is_empty() or rng.randf() < pw:
			if not bag.is_empty():
				r.erase("bagimsiz")
				kayit("%s direnişi kırıldı: artık haraç ödüyor ama mahalle bunu unutmayacak." % ad, "warn")
				b["sev"] = clampf(b["sev"] - 6.0, 0, 100)
			r["haracli"] = true
			r["birikim"] = 0.0
			r["tahsildar"] = adam["id"]
			r["tahsil_t"] = t
			b["kor"] = clampf(b["kor"] + 1.5, 0, 100)
			b["sev"] = clampf(b["sev"] - 1.5, 0, 100)
			b["tan"] = clampf(b["tan"] + 1.5, 0, 100)
			_nufuz(bid, 3.0)
			var extra := ""
			if adam["bicak"] - adam["yumruk"] > 25 and rng.randf() < 0.3:
				extra = " %s bıçağı fazla kullandı; sahibi yaralandı." % adam["ad"]
				b["sev"] = clampf(b["sev"] - 5, 0, 100)
			if rakip != "":
				ofke[rakip] = minf(60.0, ofke[rakip] + 6.0)
				gerginlik.ekle("oyuncu", rakip, 4.0, "%s'ın esnafından haraç aldın" % hakim_ad(rakip))
			kayit("%s: %s haraç bağladı. Haftalık ~%s.%s" % [ad, adam["ad"], para(haftalik(i)), extra], "good")
		else:
			b["sev"] = clampf(b["sev"] - 1, 0, 100)
			if rng.randf() < 0.35:
				adam["gorev"] = "tutuklu"
				kayit("%s: %s esnafı ikna edemedi ve karakola götürüldü. Üç gün sonra çıkar." % [ad, adam["ad"]], "bad")
				gorevler.append({"adam": adam["id"], "hedef": i, "gorev": "tutuklu", "basla": t, "yol": 0, "bitis": t + 3 * DAY, "yolu": PackedVector3Array()})
			else:
				kayit("%s: %s sahibi ikna edemedi. Daha becerikli bir adam gönder (beceri %d < direnç %d)." % [ad, adam["ad"], beceri(adam), need], "warn")
	elif g["gorev"] == "topla":
		if not r["haracli"]:
			kayit("%s: haraç artık sende değil." % ad, "warn")
			return
		var direnir := rng.randf() < direnis_sansi(adam, bid, b)
		var brut := int(round(r["birikim"] * tahsil_carpani(adam) * (0.5 if direnir else 1.0)))
		var zim := int(round(brut * zimmet_orani(adam)))
		var al := brut - zim
		if g.get("pay", false):
			al -= int(round(al * TAHSIL_PAY))
			adam["sadakat"] = minf(100.0, a_sad(adam) + 0.5)
		r["birikim"] = 0.0
		r.erase("uyari_harac")
		kal("Haraç tahsilatı · " + str(ad))
		kirli += al
		kayit("%s: %s %s topladı%s." % [ad, adam["ad"], para(al), " (sahibi yarısını ödedi)" if direnir else ""], "warn" if direnir else "good")
		if zim >= 5:
			kayit("%s paranın %s kadarını cebe indirmiş gibi (sadakati düşük)." % [adam["ad"], para(zim)], "warn")
			adam["sadakat"] = maxf(0.0, a_sad(adam) - 1.0)
		if adam.get("acimasiz", 50) > 65:
			b["sev"] = clampf(b["sev"] - 1.0, 0, 100)   # merhametsiz tahsildar mahalleyi soğutur
		var iz: float = 0.05 + (0.10 if adam.get("sabika", 0) >= 3 else 0.0) + (0.05 if adam.get("acimasiz", 50) > 65 else 0.0) - adam["zeka"] / 1000.0
		if rng.randf() < iz:
			polis.kanit(2.0, "%s toplarken dikkat çekti." % adam["ad"])
	elif g["gorev"] == "koru":
		r["korumaBitis"] = t + 7 * DAY
		b["sev"] = clampf(b["sev"] + 1, 0, 100)
		kayit("%s: %s bir hafta boyunca kapıda nöbet tutacak." % [ad, adam["ad"]], "info")

# ---------- mahalle işleri ----------
func bolge_is(id: String, tur: String) -> Dictionary:
	var b: Dictionary = bolge[id]
	if not erisim(id):
		return hata("%s'a girmek için önce komşu bir mahalleye hakim olmalısın." % harita.bolgeler[id]["ad"])
	var gun: int = tarih()["gun"]
	if b["sonIs"].get(tur, -99) + BEKLEME[tur] > gun:
		return hata("Bu işi bu mahallede %d günde bir yapabilirsin." % BEKLEME[tur])
	var onceki := hakim_of(id)
	var kayip: float = 1.0 - b["inf"].get("oyuncu", 0.0) / 120.0
	var rakip := onceki if onceki != "" and onceki != "oyuncu" else ""
	var direnc: float = (1.0 - b["inf"].get(rakip, 0.0) / 150.0 if rakip != "" else 1.0) * (0.6 + 0.6 * b["tan"] / 100.0)
	var e := etki(b, id)
	var kazan := 0.0
	var ad: String = harita.bolgeler[id]["ad"]
	if tur == "himaye":
		if not harcama(120, "kirli", "Mahalle işi: himaye"):
			return hata("Para yetmiyor ($120).")
		kazan = 7.0 * kayip * direnc * (0.7 + 0.5 * e["s"] + 0.2 * e["k"])
		b["sev"] = clampf(b["sev"] + 2, 0, 100)
		b["kor"] = clampf(b["kor"] + 2, 0, 100)
		kayit("%s: esnafa \"himaye\" sattın (nüfuz +%.1f)." % [ad, kazan], "info")
	elif tur == "hediye":
		if not harcama(200, "temiz", "Mahalle işi: hediye"):
			return hata("Temiz para yetmiyor ($200).")
		kazan = 4.0 * kayip * direnc * (0.6 + 0.7 * e["s"])
		b["sev"] = clampf(b["sev"] + 8.0 * (1.0 - b["sev"] / 120.0), 0, 100)
		b["kor"] = clampf(b["kor"] - 2, 0, 100)
		b["huzur"] = clampf(b["huzur"] + 8, 0, 100)
		kayit("%s: mahalleye ziyafet verdin (nüfuz +%.1f, huzur +8)." % [ad, kazan], "good")
	else:
		if adamlar.is_empty():
			return hata("Bu iş için ekibinde en az bir adam olmalı.")
		if not harcama(150, "kirli", "Mahalle işi: göz dağı"):
			return hata("Para yetmiyor ($150).")
		kazan = 11.0 * kayip * direnc * (0.7 + 0.6 * e["k"] + 0.2 * e["s"])
		b["kor"] = clampf(b["kor"] + 10.0 * (1.0 - b["kor"] / 120.0), 0, 100)
		b["sev"] = clampf(b["sev"] - 6, 0, 100)
		b["huzur"] = clampf(b["huzur"] - 8, 0, 100)
		if rakip != "":
			ofke[rakip] = minf(60.0, ofke[rakip] + 20.0)
		kayit("%s: %s sindirdin (nüfuz +%.1f, huzur −8)." % [ad, (hakim_ad(rakip) + " adamlarını") if rakip != "" else "sokak çetelerini", kazan], "warn")
	add_inf(b, "oyuncu", kazan)
	b["tan"] = clampf(b["tan"] + {"himaye": 3, "hediye": 4, "gozdagi": 6}[tur] * (1.0 - b["tan"] / 120.0), 0, 100)
	b["sonIs"][tur] = gun
	_hakim_degisti(id, onceki)
	degisti.emit()
	return tamam()

func bolge_yatirim(id: String) -> Dictionary:
	var b: Dictionary = bolge[id]
	if hakim_of(id) != "oyuncu":
		return hata("Yalnızca hakim olduğun mahalleye yatırım yaparsın.")
	var ay: int = tarih()["ay"]
	if b["yatirimAy"] == ay:
		return hata("Bu mahalleye bu ay zaten yatırım yaptın.")
	if b["servet"] >= SERVET_MAX and b["ilerleme"] >= 99:
		return hata("Mahalle zaten en büyük hâlinde.")
	if not harcama(400, "temiz", "Mahalle yatırımı"):
		return hata("Temiz para yetmiyor ($400).")
	b["yatirimAy"] = ay
	_ilerlet(id, 35.0)
	add_inf(b, "oyuncu", 2.0 * (1.0 - b["inf"].get("oyuncu", 0.0) / 120.0))
	kayit("%s'a yatırım yaptın." % harita.bolgeler[id]["ad"], "good")
	degisti.emit()
	return tamam()

func bolge_harac(id: String, v: int) -> Dictionary:
	if hakim_of(id) != "oyuncu":
		return hata("Yalnızca hakim olduğun mahalleden haraç toplarsın.")
	bolge[id]["harac"] = clampi(v, 0, HARAC.size() - 1)
	degisti.emit()
	return tamam()

func _ilerlet(id: String, miktar: float) -> void:
	var b: Dictionary = bolge[id]
	var ad: String = harita.bolgeler[id]["ad"]
	b["ilerleme"] += miktar
	while b["ilerleme"] >= 100.0 and b["servet"] < SERVET_MAX:
		b["ilerleme"] -= 100.0
		b["servet"] += 1
		kayit("%s büyüdü (%s)." % [ad, "★".repeat(b["servet"])], "good" if hakim_of(id) == "oyuncu" else "info")
	if b["servet"] >= SERVET_MAX:
		b["ilerleme"] = minf(b["ilerleme"], 99.0)
	while b["ilerleme"] < 0.0 and b["servet"] > 1:
		b["ilerleme"] += 100.0
		b["servet"] -= 1
		kayit("%s küçüldü (%s)." % [ad, "★".repeat(b["servet"])], "bad" if hakim_of(id) == "oyuncu" else "info")
	if b["servet"] <= 1:
		b["ilerleme"] = maxf(b["ilerleme"], 0.0)

# ---------- zaman ----------
# Gerçek zamanlı akış: sokak.gd her karede çağırır (delta oyun hızıyla zaten ölçeklenmiş).
func ilerle(delta: float) -> void:
	_kesir += delta * DK_SN
	var n := int(_kesir)
	if n <= 0:
		return
	_kesir -= n
	for k in n:
		t += 1
		if t % 60 == 0:
			_saat()
		if t % DAY == 0:
			_gun()
			if (t / DAY) % DAYS_PER_MONTH == 0:
				_ay()
	degisti.emit()

# Zamanı ileri sar (evde bekleme/uyku). Olaylar normal işler.
func bekle(dakika: int) -> void:
	ilerle(float(dakika) / DK_SN)

# Hizli bekleme/uyku: dunya gercekten akar (grup, trafik, yayalar), sadece hizlanir. sokak.gd surer.
var uyku_hedef := -1
var _uyku_gercek := false
var _uyku_yer := -1

func bekle_hizli(dk: int) -> void:
	if uyku_hedef >= 0:
		return
	uyku_hedef = t + dk
	_uyku_gercek = false
	degisti.emit()

func uyu() -> void:
	if uyku_hedef >= 0:
		return
	var gun_dk := t % DAY
	var hedef := 7 * 60
	var dk := hedef - gun_dk if gun_dk < hedef else DAY - gun_dk + hedef
	_uyku_yer = ic_mekan
	kis_k.uyku_baslat()
	uyku_hedef = t + dk
	_uyku_gercek = true
	degisti.emit()

# Uykuyu/beklemeyi yarıda kes (oyuncu isteğiyle). Uyunan saatlerin dinlenmesi zaten saat saat işlendi.
func uyku_kes() -> void:
	if uyku_hedef < 0:
		return
	uyku_hedef = -1
	if _uyku_gercek:
		kis_k.uyku_bitti()
		kayit("Erken kalktın (%s)." % saat_yazi(), "info")
	_uyku_gercek = false
	degisti.emit()

func uyku_bitir() -> void:
	uyku_hedef = -1
	if _uyku_gercek:
		kis_k.uyku_bitti()
		kayit("Sabaha kadar uyudun.", "info")
		_gece_baskini(_uyku_yer)
	_uyku_gercek = false
	degisti.emit()

# Aranıyorsan evin bilinen adrestir: gece baskını riski. Otelde (rastgele oda) çok daha güvendesin.
func _gece_baskini(yer: int) -> void:
	if arama < 55.0 or yer < 0 or not son.is_empty():
		return
	var evde: bool = yer == _ev
	var sans: float = (arama - 50.0) / 110.0 if evde else maxf(0.0, (arama - 85.0) / 300.0)
	if rng.randf() >= sans:
		return
	var ceza := minf(300.0, kirli * 0.4 + temiz * 0.1)
	harcama(ceza, "kirli", "Gece baskını")
	kis_k.stres_ekle(25.0)
	arama = minf(100.0, arama + 4.0)
	ilgi_k.darbe()
	kayit("Polis sabaha karşı %s baskın yaptı! Seni yakalayamadılar ama $%d götürdüler. %s" % ["evine" if evde else "otel odana", int(ceza), "Aranıyorsan evde yatma: otele geç." if evde else ""], "bad")

func _saat() -> void:
	kis_k.saat()
	kis_k.tan_kontrol()
	firsat_k.saat()
	kart_k.sure_kontrol()
	ist_k.saat()
	if not vardiya.is_empty() and t >= vardiya["bitis"]:
		kal("Mesai ücreti · " + str(harita.yerler[vardiya["bina"]]["ad"]))
		temiz += vardiya["ucret"]
		kayit("Vardiya bitti: %s kazandın (%s)." % [para(vardiya["ucret"]), harita.yerler[vardiya["bina"]]["ad"]], "good")
		if vardiya.get("meslek", false):
			meslek.mesai_bitti()
		vardiya = {}
	for g in gorevler.duplicate():
		if t >= g["bitis"]:
			gorevler.erase(g)
			if g["gorev"] == "tutuklu":
				var a := adam_bul(g["adam"])
				if not a.is_empty():
					a["gorev"] = ""
					kayit(("%s iyileşti." if g.get("yarali", false) else "%s karakoldan çıktı.") % a["ad"], "info")
			elif g["gorev"] == "sozlesme":
				isler_k.coz(g)
			else:
				_coz(g)

# ---------- kayıt / yükleme ----------
func durum_al() -> Dictionary:
	return {"t": t, "temiz": temiz, "kirli": kirli, "bolge": bolge, "ofke": ofke, "ittifak": ittifak, "adamlar": adamlar, "gorevler": gorevler,
		"isy": isy, "arama": arama, "oyuncu_silah": oyuncu_silah, "defter": defter, "sayac": _sayac, "uyeler": uyeler, "uid": _uid, "pid": _pid, "ziyaret": ziyaret, "gozlem": gozlem, "muhbir": muhbir, "ajan_sogutma": ajan_sogutma, "profil": profil, "vardiya": vardiya, "kira_borc": kira_borc, "ev": _ev, "zf": zf, "son": son, "arac": arac, "mes": mes, "borc": borc, "akl": akl, "pol": pol, "gerg": gerg, "fk": fk, "yol": yol, "kis": kis, "pazar": pazar, "isler": isler, "kara": kara, "sil": sil, "yet": yet, "aile": aile, "un": un, "nuf": nuf, "kotu": kotu, "kaz": kaz, "hqb": hqb, "dunya": dunya, "ist": ist, "buro": buro, "koz": koz, "mir": mir, "acilis": acilis, "gaz": gaz, "firsat": firsat, "kal": kasa_def, "om": oda_mob, "gy": giysi, "tc": tic, "eml": eml, "kc": kc, "tohum": tohum}

func durum_yukle(d: Dictionary) -> void:
	_kal_kapali = true
	t = d["t"]
	temiz = d["temiz"]
	kirli = d["kirli"]
	bolge = d["bolge"]
	hqb = d.get("hqb", hqb)
	dunya = d.get("dunya", dunya)
	for f in dunya.get("sal", {}):
		FAK[f]["saldirgan"] = snappedf(FAK_SAL0[f] * dunya["sal"][f], 0.01)
	koz = d.get("koz", koz_k.yeni())
	buro = d.get("buro", buro_k.yeni())
	ist = d.get("ist", {})
	var ist_yeni: bool = ist.is_empty()
	ofke = d["ofke"]
	adamlar.assign(d["adamlar"])
	gorevler.assign(d["gorevler"])
	isy = d["isy"]
	arama = d["arama"]
	oyuncu_silah = d.get("oyuncu_silah", "tabanca")
	defter.assign(d["defter"])
	_sayac = d["sayac"]
	if d.has("uyeler"):
		uyeler = d["uyeler"]
		_uid = d["uid"]
	_pid = d.get("pid", 0)
	ziyaret = d.get("ziyaret", {})
	gozlem = d.get("gozlem", {})
	muhbir = d.get("muhbir", muhbir)
	ajan_sogutma = d.get("ajan_sogutma", {})
	if d.has("profil"):
		profil = d["profil"]
		profil["aile_ad"] = load("res://scripts/core/profil.gd").aile_adi(profil)
		FAK["oyuncu"]["ad"] = profil["aile_ad"]
		ozet = load("res://scripts/core/profil.gd").ozet(profil)
	vardiya = d.get("vardiya", {})
	kira_borc = d.get("kira_borc", 0.0)
	_ev = d.get("ev", _ev)
	tohum = int(d.get("tohum", 0))   # eski kayıtlar 0: eski sabit düzen
	zf = d.get("zf", {"kampanya": 0.0, "durust_ay": 0, "hakim_ay": 0})
	son = d.get("son", {})
	arac = d.get("arac", {"tip": "", "yakit": 0.0, "kullan": false, "ariza": 0, "yol": 0.0})
	mes = d.get("mes", meslek.yeni())
	borc = d.get("borc", borc_k.yeni())
	akl = d.get("akl", aklama_k.yeni())
	pol = d.get("pol", polis.yeni())
	gerg = d.get("gerg", {})
	ittifak = d.get("ittifak", {})
	fk = d.get("fk", {})
	mir = d.get("mir", miras_k.yeni())
	yol = d.get("yol", yol_k.yeni())
	kis = d.get("kis", kis_k.yeni())
	pazar = d.get("pazar", {})
	isler = d.get("isler", isler_k.yeni())
	kara = d.get("kara", {"liste": [], "seq": 1})
	yet = d.get("yet", yet_k.yeni())
	aile = d.get("aile", aile_k.yeni())
	un = d.get("un", un_k.yeni())
	kisi_k.hazirla()
	nuf = d.get("nuf", nuf_k.yeni())
	kotu = d.get("kotu", kotu_k.yeni())
	kaz = d.get("kaz", {})
	kasa_def = d.get("kal", {"ay": {}, "son": []})
	oda_mob = d.get("om", {})
	giysi = d.get("gy", {})
	tic = d.get("tc", tic_k.yeni())
	eml = d.get("eml", eml_k.yeni())
	kc = d.get("kc", kc_k.yeni())
	_kal_kapali = false
	firsat = d.get("firsat", firsat_k.yeni())
	acilis = d.get("acilis", {"daire": true, "calisti": true})
	gaz = d.get("gaz", {})
	if gaz.is_empty():
		gaz = gaz_k.yeni()
		gaz_k.baslat()
	if d.has("sil"):
		sil = d["sil"]
	else:
		sil_k.migrate()
	if not yet.has("p") or yet["p"].is_empty():
		yet_k.baslat()
	_eksikleri_tamamla()
	if ist_yeni:
		ist = ist_k.yeni()
		ist_k.baslat()
	kis_k._son_t = t
	degisti.emit()

# Eski kayıtlarda sonradan eklenen alanlar yoktur: varsayılanlarıyla doldur.
func _eksikleri_tamamla() -> void:
	var KY := preload("res://scripts/core/kayitlar.gd")
	for c in [[tic, tic_k.yeni()], [mes, meslek.yeni()], [borc, borc_k.yeni()], [akl, aklama_k.yeni()], [pol, polis.yeni()], [mir, miras_k.yeni()],
			[yol, yol_k.yeni()], [kis, kis_k.yeni()], [isler, isler_k.yeni()], [yet, yet_k.yeni()], [aile, aile_k.yeni()],
			[un, un_k.yeni()], [nuf, nuf_k.yeni()], [kotu, kotu_k.yeni()], [koz, koz_k.yeni()], [firsat, firsat_k.yeni()], [gaz, gaz_k.yeni()],
			[kasa_def, {"ay": {}, "son": []}], [zf, {"kampanya": 0.0, "durust_ay": 0, "hakim_ay": 0}],
			[arac, {"tip": "", "yakit": 0.0, "kullan": false, "ariza": 0, "yol": 0.0}]]:
		KY.tamamla(c[0], c[1])

# ---------- günlük rastgele olaylar ----------
func _olay() -> void:
	if rng.randf() > 0.3:
		return
	var harackilar: Array = isy.keys().filter(func(i): return isy[i]["haracli"])
	var idler: Array = harita.bolgeler.keys()
	var bid: String = idler[rng.randi() % idler.size()]
	var bad: String = harita.bolgeler[bid]["ad"]
	var b: Dictionary = bolge[bid]
	match rng.randi() % 6:
		0:
			if harackilar.is_empty():
				return
			var i: int = harackilar[rng.randi() % harackilar.size()]
			isy[i]["birikim"] = 0.0
			arama = minf(100.0, arama + 6.0)
			kayit("Polis %s'a baskın yaptı: biriken haraç el konuldu, arama arttı." % harita.yerler[i]["ad"], "bad")
		1:
			if harackilar.is_empty():
				return
			arama = minf(100.0, arama + 8.0)
			kayit("Biri polise seni ihbar etti. Arama arttı.", "bad")
		2:
			if harackilar.is_empty():
				return
			var i2: int = harackilar[rng.randi() % harackilar.size()]
			var m := 30 + rng.randi() % 51
			kal("Esnaf bahşişi")
			kirli += m
			kayit("%s sahibi minnet duydu, $%d kirli bahşiş bıraktı." % [harita.yerler[i2]["ad"], m], "good")
		3:
			var f: String = NPC[rng.randi() % NPC.size()]
			add_inf(b, f, 2.0)
			kayit("%s'da %s adamları görünür oldu (nüfuz arttı)." % [bad, FAK[f]["ad"]], "warn")
		4:
			b["huzur"] = maxf(0.0, b["huzur"] - 5.0)
			kayit("%s'da hırsızlık dalgası: huzur düştü." % bad, "warn")
		5:
			b["huzur"] = minf(100.0, b["huzur"] + 5.0)
			b["sev"] = minf(100.0, b["sev"] + 2.0)
			kayit("%s'da mahalle şenliği: huzur ve sevgi arttı." % bad, "good")

# Yasal (vergiye tabi, aklamaya esas) temiz gelir
func yasal(x: float, et: String = "İşletme geliri") -> void:
	kal(et)
	temiz += x
	akl["yasal"] += x

func _gun() -> void:
	load("res://scripts/core/telemetri.gd").yaz(int(t), "gun", "temiz %d kirli %d adam %d isyeri %d" % [int(temiz), int(kirli), adamlar.size(), isy.size()])
	_olay()
	gaz_k.gun()
	meslek.gun()
	polis.gun()
	sabika_k.gun()
	yol_k.gun()
	tic_k.gun()
	eml_k.gun()
	kc_k.gun()
	isl.gunluk()
	kara_k.gun()
	ilgi_k.gun()
	yet_k.gun()
	un_k.gun()
	kisi_k.gun()
	koz_k.gun()
	kaz_k.gun()
	nuf_k.gun()
	sil_k.gun()
	ist_k.gun()
	buro_k.gun()
	for i in isy:
		var r: Dictionary = isy[i]
		if r.get("bos", false):
			_bos_gun(i, r)
			continue
		var w := haftalik(i)
		if r["sahip"]:
			if r.get("kira_mi", false):
				_kira_gun(i, r)
			if r.has("kiraci") or r.has("yazihane"):
				continue
			buro_k.gelir_birak(i, w * 1.5 / 7.0 * isl.carpan(i) * eml_k.gelir_k(i) * yol_k.yasal_carpan() * tic_k.gelir_carpan(i) * maxf(0.3, 1.0 + aile_k.etki("gelir_mesru")), "İşletme geliri · " + str(harita.yerler[i]["ad"]))
			continue
		if not r["haracli"]:
			continue
		r["birikim"] = minf(w * 3.0, r["birikim"] + w / 7.0 * yol_k.harac_carpan())
		_tahsil_et(i, r)
		if r["birikim"] >= w * 2.9:
			if not r.get("uyari_harac", false):
				r["uyari_harac"] = true
				kayit("%s: haraç birikti, kimse uğramıyor. Toplatmazsan esnaf ödemeyi keser (ya da tahsildara pay ver)." % harita.yerler[i]["ad"], "warn")
			elif rng.randf() < 0.035:
				r["haracli"] = false
				r["birikim"] = 0.0
				r.erase("uyari_harac")
				kayit("%s: haracı soran olmayınca esnaf ödemeyi kesti." % harita.yerler[i]["ad"], "bad")
				continue
		var bid: String = harita.yerler[i]["bolge"]
		var hk := hakim_of(bid)
		if hk != "" and hk != "oyuncu" and t >= r["korumaBitis"] and rng.randf() < 0.012:
			r["haracli"] = false
			r["birikim"] = 0.0
			kayit("%s: %s adamları esnafı geri aldı; haracı artık onlara ödüyor." % [harita.yerler[i]["ad"], hakim_ad(hk)], "bad")

# Haraç bağlayan adam o yerin tahsildarıdır: haftada bir boştaysa kendiliğinden gidip toplar.
func _tahsil_et(i: int, r: Dictionary) -> void:
	if not r.get("pay", false):
		return   # pay verilmedikçe kimse kendiliğinden toplamaz
	var th := adam_bul(int(r.get("tahsildar", 0)))
	if th.is_empty() or a_sad(th) < TAHSIL_SADAKAT:
		r["pay"] = false
		kayit("%s: %s artık güvenilir bir tahsildar yok; haracı kendin toplatmalısın." % [harita.yerler[i]["ad"], th.get("ad", "orada")], "warn")
		return
	if t < int(r.get("tahsil_t", t)) + 7 * DAY or r["birikim"] < 1.0:
		return
	var id: int = int(r.get("tahsildar", 0))
	var a := adam_bul(id)
	if a.is_empty():
		id = 0
		r.erase("tahsildar")
	elif a["gorev"] != "":
		return   # meşgul; yarın tekrar dener
	var s := gorev_ver(i, "topla", id)
	if s.get("ok", false):
		r["tahsil_t"] = t
		gorevler[gorevler.size() - 1]["pay"] = true

# Tahsildara pay ver / payı kes. secili: panelde seçilen adam (0: en güvenilir olan).
func tahsil_pay(i: int, secili: int = 0) -> Dictionary:
	var r: Dictionary = isy[i]
	if r.get("pay", false):
		r["pay"] = false
		degisti.emit()
		return tamam("Pay kesildi. Haracı artık sen toplatacaksın.")
	if not r["haracli"]:
		return hata("Burada haraç bağlı değil.")
	var a := adam_bul(secili if secili > 0 else int(r.get("tahsildar", 0)))
	if a.is_empty() or (secili <= 0 and a_sad(a) < TAHSIL_SADAKAT):
		for x in adamlar:
			if a.is_empty() or a_sad(x) > a_sad(a):
				a = x
	if a.is_empty():
		return hata("Ekibinde adam yok.")
	if a_sad(a) < TAHSIL_SADAKAT:
		return hata("%s güvenilir değil (sadakat %d, en az %d gerek)." % [a["ad"], a_sad(a), TAHSIL_SADAKAT])
	r["pay"] = true
	r["tahsildar"] = a["id"]
	r["tahsil_t"] = t - 7 * DAY
	r.erase("uyari_harac")
	degisti.emit()
	return tamam("%s haftada bir kendisi toplayacak; paranın %%%d'si onun." % [a["ad"], int(TAHSIL_PAY * 100)])

# Esnaf kapanır -> ilan çıkar; ilanlar zamanla başka birine kiralanır.
func _ilan_ay() -> void:
	for i in isy:
		var r: Dictionary = isy[i]
		if r["sahip"] or r["tur"] in ["luks", "resmi", "depo"]:
			continue
		if r.get("bos", false):
			if r.get("elde", "") == "" and rng.randf() < 0.07:
				r["bos"] = false
				kayit("%s yeni bir kiracıya verildi, ilan kalktı." % harita.yerler[i]["ad"], "info")
		elif rng.randf() < 0.03:
			r["bos"] = true
			r["haracli"] = false
			r["birikim"] = 0.0
			r["devren"] = r["tur"] != "konut" and rng.randf() < 0.5
			kayit("%s kapandı: dükkân kiralık/satılık ilanına çıktı." % harita.yerler[i]["ad"], "info")

func _ay() -> void:
	isl.ay()
	eml_k.ay()
	kara_k.ay()
	meslek.ay()
	aklama_k.ay()
	nuf_k.ay()
	kotu_k.ay()
	kis_k.salgin_ay()
	polis.ay()
	borc_k.ay()
	gerginlik.ay()
	rakip_k.ay()
	koz_k.ay()
	miras_k.ay()
	_ilan_ay()
	var kira: float = ozet.get("kira", 0)
	if kira > 0.0:
		var borc := kira + kira_borc
		if temiz >= borc:
			kal("Oda kirası")
			temiz -= borc
			kira_borc = 0.0
			kayit("Oda kirası ödendi: %s." % para(borc), "info")
		else:
			kira_borc = borc
			kayit("Kirayı ödeyemedin (borç %s). Ev sahibi sabırsızlanıyor." % para(borc), "bad")
	if profil.get("koken", "") == "aile":
		kal("Aile aylık payı")
		kirli += 80.0
		kayit("%s'dan aylık pay: %s kirli." % [load("res://scripts/core/profil.gd").AILELER[profil["aile"]]["ad"], para(80.0)], "good")
	var onceki := {}
	for id in bolge:
		onceki[id] = hakim_of(id)
	var harac_toplam := 0.0
	var maas := 0.0
	for id in bolge:
		var b: Dictionary = bolge[id]
		if b["garnizon"] > 0:
			maas += b["garnizon"] * 40.0
		if hakim_of(id) == "oyuncu":
			var tt: Array = HARAC[b["harac"]]
			var ee := etki(b, id)
			var gelir := int(round(HAVUZ * b["servet"] * tt[1] * (0.6 + 0.4 * b["huzur"] / 100.0) * clampf(0.7 + 0.25 * ee["s"] + 0.25 * ee["k"], 0.5, 1.3)))
			var hd: Array = [[3, -2], [0, 1], [-2, 2], [-5, 4]][b["harac"]]
			b["sev"] = clampf(b["sev"] + hd[0], 0, 100)
			b["kor"] = clampf(b["kor"] + hd[1], 0, 100)
			if gelir > 0:
				kal("Mahalle haracı")
				kirli += gelir
				harac_toplam += gelir
	if adamlar.size() > 0:
		var gider := adamlar.size() * EKIP_MAAS
		if harcama(gider, "kirli", "Adam maaşı"):
			maas += gider
		else:
			var son: Dictionary = adamlar[adamlar.size() - 1]
			if son["gorev"] == "":
				adamlar.pop_back()
				kayit("Ekibin maaşını ödeyemedin, %s çekip gitti." % son["ad"], "bad")
	for id in bolge:
		var b: Dictionary = bolge[id]
		b["sev"] += (30.0 - b["sev"]) * 0.04
		b["kor"] *= 0.95
		if hakim_of(id) == "oyuncu":
			b["tan"] = clampf(b["tan"] + 1.5, 0, 100)
		else:
			b["tan"] = maxf(30.0 if id == "southside" else 0.0, b["tan"] * 0.94)
	if harac_toplam > 0.0 or maas > 0.0:
		kayit("AYLIK: haraç %s · maaşlar %s." % [para(harac_toplam), para(maas)], "info")
	for id in bolge:
		var b: Dictionary = bolge[id]
		var hk := hakim_of(id)
		var ik := 0.0
		for f in b["inf"]:
			if f != hk:
				ik = maxf(ik, b["inf"][f])
		var ceza: float = [-4.0, 0.0, 5.0, 12.0][b["harac"]] if hk == "oyuncu" else 0.0
		var rakip_ceza := (ik - 20.0) * 0.8 if ik > 20.0 else 0.0
		var hedef := clampf(65.0 + (b["sev"] - 40.0) / 8.0 + 4.0 * minf(b["garnizon"], GARNIZON_MAX) - rakip_ceza - ceza, 0.0, 100.0)
		b["huzur"] = clampf(b["huzur"] + (hedef - b["huzur"]) * 0.35, 0, 100)
		var g: float = -8.0 if b["huzur"] < 30.0 else 4.5 + (b["huzur"] - 50.0) / 10.0 + (rng.randf() - 0.5) * 5.0
		if hk == "oyuncu" and b["harac"] == 3:
			g -= 3.0
		_ilerlet(id, g)
	for f in NPC:
		var ofke_c: float = 1.0 + ofke[f] / 30.0
		var k := kudret(f)
		for id in bolge:
			if hakim_of(id) == f:
				add_inf(bolge[id], f, 1.2)
		var adaylar := []
		for id in bolge:
			if hakim_of(id) == f:
				continue
			var var_komsu := false
			for n in KOMSU[id]:
				if hakim_of(n) == f:
					var_komsu = true
			if not var_komsu:
				continue
			var b: Dictionary = bolge[id]
			var hk := hakim_of(id)
			var w: float = (1.0 / (1.0 + (b["inf"].get(hk, 0.0) / 30.0 if hk != "" else 0.0))) * (0.7 + b["servet"] * 0.15)
			if hk == "oyuncu":
				w *= ofke_c
			adaylar.append([id, w])
		if adaylar.is_empty():
			continue
		var p: float = clampf(0.1 + 0.012 * k, 0.0, 0.5) * FAK[f]["saldirgan"] * ofke_c
		if rng.randf() >= p:
			continue
		var top := 0.0
		for a in adaylar:
			top += a[1]
		var r := rng.randf() * top
		var hedef_id: String = adaylar[0][0]
		for a in adaylar:
			r -= a[1]
			if r <= 0.0:
				hedef_id = a[0]
				break
		var b: Dictionary = bolge[hedef_id]
		var hk := hakim_of(hedef_id)
		var kazan := 4.0 + rng.randf() * 5.0 + k / 6.0
		if hk == "oyuncu" or b["inf"].get("oyuncu", 0.0) > 0.0:
			kazan = maxf(1.5, kazan - 1.8 * b["garnizon"] - 1.0)
		add_inf(b, f, kazan)
		b["huzur"] = clampf(b["huzur"] - 5, 0, 100)
		var hed_ad: String = harita.bolgeler[hedef_id]["ad"]
		if hk != "":
			kayit("%s, %s'in %s'daki hâkimiyetini zorluyor." % [hakim_ad(f), hakim_ad(hk), hed_ad], "warn" if hk == "oyuncu" else "info")
			gerginlik.ekle(f, hk, 3.0 + kazan / 4.0, "%s'da esnafa haraç" % hed_ad)
		else:
			kayit("%s sahipsiz %s'a el attı." % [hakim_ad(f), hed_ad], "info")
	for f in NPC:
		ofke[f] *= 0.8
	for id in bolge:
		_hakim_degisti(id, onceki[id])
	zafer.ay()
	arac_k.ay()
