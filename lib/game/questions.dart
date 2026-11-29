/// EmuKim durum kartları. Sunucudaki `questions` tablosu bu listeden üretilir
/// (python3 tool/gen_questions_sql.py). Kimlik = listedeki sıra; yalnızca
/// sona ekleyin, araya eklemeyin.
enum QCat {
  arkadas('Arkadaş grubu'),
  okul('Okul'),
  is_('İş'),
  aile('Aile grubu'),
  flort('Flört'),
  gunluk('Günlük aksilik'),
  gece('Gece modu');

  const QCat(this.label);
  final String label;

  /// Sunucudaki kategori kodu.
  String get code => name.replaceAll('_', '');
  static QCat fromCode(String c) => values.firstWhere((e) => e.code == c);
}

class Question {
  const Question(this.cat, this.text);
  final QCat cat;
  final String text;
}

const List<Question> kQuestionBank = [
  // --- ilk 46 (kimlikler korunuyor)
  Question(
    QCat.arkadas,
    "Gruba 'aşağıdayım' yazdın ama hâlâ evdesin. Camdan baktıklarını söylediler. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın 'beş dakikaya geliyorum' dedi. Onu tanıyorsun. Gruba ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Aile grubunda teyzen sabah 6'da 'Hayırlı cumalar' gifi attı ve senden cevap bekliyor. Ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Hocan sınavdan bir gün önce 'yarın sürpriz var' diye mesaj attı. Sınıf grubuna ne yazarsın?",
  ),
  Question(
    QCat.is_,
    "Patronun saat 23.40'ta 'Müsait misin?' yazdı. Ne cevap verirsin?",
  ),
  Question(
    QCat.flort,
    "Hoşlandığın kişi hikâyene sadece 🔥 attı. Ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Kargocu 'adreste bulunamadı' notu bırakmış ama bütün gün evdeydin. Müşteri hizmetlerine ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Grupta herkes plan yaparken sen üç saattir sessizsin ve biri seni etiketledi. Ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Annen 'bu akşam misafir var, erken gel' yazdı ama sen zaten dışarıda yemek planı yaptın. Ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Ev arkadaşın bulaşıkları yine lavaboda bırakmış. Ev grubuna ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Yanlışlıkla eski sevgilinin fotoğrafını üç yıl öncesinden beğendin. Ona ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın yeni saç kesimini attı ve açıkçası pek olmamış. Ne yazarsın?",
  ),
  Question(
    QCat.is_,
    "Toplantıda kameran açık kalmış ve herkes kahvaltını izlemiş. Ekip grubuna ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Doğum günü mesajını gece yarısı atmayı unuttun, saat öğleden sonra üç. Ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Grup ödevinde kimse bir şey yapmamış, teslim yarın. Gruba ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Babana WhatsApp'ta sesli mesaj atmayı öğrettin, ilk mesajı 4 dakika sürüyor. Ne cevap verirsin?",
  ),
  Question(
    QCat.flort,
    "İlk buluşmada otuz dakika geç kalacağını fark ettin. Ne yazarsın?",
  ),
  Question(
    QCat.gece,
    "Arkadaşın gece 3'te 'uyuyor musun' yazdı. Ne cevap verirsin?",
  ),
  Question(
    QCat.gunluk,
    "Siparişin bir saattir gelmiyor ve uygulamada kurye hâlâ restoranda görünüyor. Gruba ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Kuzenin düğün davetiyesini sadece grup fotoğrafı olarak attı. Ne yazarsın?",
  ),
  Question(
    QCat.is_,
    "İş arkadaşın mikrofonu açık unutmuş ve seni çekiştirirken duyuldu. Ona özelden ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Grupta biri 'kim halı saha' dedi, sen hiç top oynamadın. Ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Otobüste telefonunun şarjı %2 ve buluşma yerini hâlâ bilmiyorsun. Son mesajın ne olur?",
  ),
  Question(
    QCat.gunluk,
    "Komşun 'arabanızı benim yerime park etmişsiniz' diye kapına not bıraktı. Apartman grubuna ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın sana borcunu sekiz aydır ödemiyor ama dün tatil fotoğrafı paylaştı. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Hoşlandığın kişi 'yarın ne yapıyorsun?' diye sordu. Ne cevap verirsin?",
  ),
  Question(
    QCat.aile,
    "Annen aile grubuna yanlışlıkla senin bebeklik fotoğrafını attı. Ne yazarsın?",
  ),
  Question(
    QCat.is_,
    "Yöneticin 'cuma günü kısa bir görüşme yapalım' yazdı ve konu belirtmedi. Ne cevap verirsin?",
  ),
  Question(
    QCat.gece,
    "Arkadaşın 'sadece bir bira' diyerek seni dışarı çağırıyor ve saat 22.00. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Grup tatili için para toplanıyor ve senin bütçen yok. Gruba ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Sınıf grubunda biri ödevin cevaplarını istedi, sen de bilmiyorsun. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Sevgilin 'bir şey konuşmamız lazım' yazdı ve çevrimdışı oldu. Ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Alarmı kurmayı unuttun ve sınava on dakika kaldı. Arkadaşına ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Teyzen 'evlilik ne zaman' diye aile grubunda sordu. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın en sevdiğin dizinin finalini spoiler'ladı. Ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Ev sahibin kirayı yüzde elli artırmak istediğini yazdı. Ne cevap verirsin?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaş grubunda senin hariç herkesin gittiği bir buluşmanın fotoğrafı paylaşıldı. Ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Kahve siparişinde ismini 'Cem' yerine 'Çam' yazmışlar. Fotoğrafını gruba atarken ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Uzun zamandır görmediğin bir arkadaşın 'acil bir şey soracağım' yazdı. Ne cevap verirsin?",
  ),
  Question(
    QCat.is_,
    "Yeni işe başladın ve ekip grubunda ilk mesajını atman gerekiyor. Ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Pazar sabahı komşunun matkap sesiyle uyandın. Apartman grubuna ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Hocan ödevini 'bunu sen mi yazdın?' notuyla geri gönderdi. Ne cevap verirsin?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın taşınmak için yardım istedi ve evi beşinci katta, asansörsüz. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Flört uygulamasında eşleştiğin kişi ilk mesaj olarak sadece 'selam' yazdı. Ne cevap verirsin?",
  ),
  Question(
    QCat.aile,
    "Aile grubunda dedeni yanlışlıkla gruptan çıkardın. Ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Yağmurda şemsiyesiz kaldın ve arkadaşın arabayla yakınlarda. Ona ne yazarsın?",
  ),
  // --- Arkadaş grubu
  Question(
    QCat.arkadas,
    "Grupta biri 'bu akşam ne yapıyoruz' diye sordu ve kimse cevap vermiyor. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın bin kişilik konserden sadece bulanık bir video attı. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Grup fotoğrafında herkes güzel çıkmış, sen gözlerin kapalı. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın 'sana bir sır vereceğim ama kimseye söyleme' yazdı ve yazmayı bıraktı. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Grubun adını biri 'Emeklilik Planı' yaptı. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın yine 'ben bu sefer kesin spora başlıyorum' dedi. Ne cevap verirsin?",
  ),
  Question(
    QCat.arkadas,
    "Restoranda hesap geldi ve herkes birden telefonuyla meşgul. Gruba ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın attığın uzun mesaja sadece 'hmm' dedi. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın üç saattir 'yazıyor…' görünüyor ama mesaj gelmiyor. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Grup tatil planında herkes farklı şehir önerdi ve oylama berabere kaldı. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın yeni sevgilisini gruba ilk kez ekledi. İlk mesajın ne olur?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın 'beni tanıyorsun, asla geç kalmam' dedi ve kırk dakika geçti. Ne yazarsın?",
  ),
  // --- Okul
  Question(
    QCat.okul,
    "Sunum sırası sende ve bilgisayar açılmıyor. Sınıf grubuna ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Hoca derse gelmedi ve sınıf yarım saattir bekliyor. Gruba ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Sınav sonuçları açıklandı ve herkes notunu paylaşıyor. Sen ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Yurtta odadaki arkadaşın gece 2'de gitar çalıyor. Ona ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Kütüphanede yer tutmak için bıraktığın çantanın yerinde başka biri oturuyor. Gruba ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Bütün dönem derse gitmedin ve finalden bir gün önce not istiyorsun. Ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Okulun sınıf grubunda biri 'yarın ders var mı?' diye beşinci kez sordu. Ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Hoca e-postana 'Sevgili öğrencim, ekte ödeviniz yok' diye cevap verdi. Ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Mezuniyet fotoğrafı için herkes kıyafet konuşuyor ve senin hiçbir fikrin yok. Ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Staj başvurusuna 'neden sizi seçelim' sorusu geldi ve tek cümle hakkın var. Ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Kantinde son tost kaldı ve iki kişi istiyorsunuz. Ona ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Ders arasında hocanın slaytında senin adın yanlış yazılmış. Gruba ne yazarsın?",
  ),
  // --- İş
  Question(
    QCat.is_,
    "Pazartesi sabahı 8.59'da 'günaydın ekip, hafta harika geçsin!' mesajı geldi. Ne cevap verirsin?",
  ),
  Question(
    QCat.is_,
    "Toplantı daveti 'kısa bir senkron' diyor ve iki saat sürecek. Ne yazarsın?",
  ),
  Question(QCat.is_, "İzindesin ve iş grubunda adın geçti. Ne yazarsın?"),
  Question(
    QCat.is_,
    "Müşteri e-postasına yanlışlıkla 'Sevgilim' diye başladın ve gönderdin. Ne yazarsın?",
  ),
  Question(
    QCat.is_,
    "Mutfakta yoğurdun yine kaybolmuş. Ofis grubuna ne yazarsın?",
  ),
  Question(
    QCat.is_,
    "Zam görüşmesi için yöneticine tek cümlelik bir mesaj atacaksın. Ne yazarsın?",
  ),
  Question(
    QCat.is_,
    "Uzaktan çalışırken internetin kesildi ve toplantıdan düştün. Ne yazarsın?",
  ),
  Question(
    QCat.is_,
    "İş arkadaşın emekli oluyor ve kart imzalanıyor. Karta ne yazarsın?",
  ),
  Question(
    QCat.is_,
    "Yöneticin sunumundaki yazım hatasını herkesin önünde fark etti. Ona ne yazarsın?",
  ),
  Question(
    QCat.is_,
    "Cuma 17.55'te 'acil bir şey çıktı' diye mesaj geldi. Ne cevap verirsin?",
  ),
  Question(
    QCat.is_,
    "Mesai arkadaşın her toplantıda 'buna bir de şöyle bakalım' diyor. Ona özelden ne yazarsın?",
  ),
  Question(
    QCat.is_,
    "Ekip yemeğinde kimin ne yiyeceği oylanıyor ve sen diyettesin. Ne yazarsın?",
  ),
  // --- Aile grubu
  Question(
    QCat.aile,
    "Annen sana 'neredesin' diye üç kez aradı ve şimdi 'tamam' yazdı. Ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Babam aile grubuna 'telefonum bozuldu' diye telefonundan yazdı. Ne cevap verirsin?",
  ),
  Question(
    QCat.aile,
    "Bayramda el öpmeye gidemeyeceksin ve teyzene haber vermen gerekiyor. Ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Kardeşin senin kıyafetini izinsiz giyip fotoğraf paylaşmış. Ona ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Aile grubunda dayın bir haberin doğru olduğunu iddia ediyor ve haber sahte. Ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Annen 'yemek yaptım, gel' yazdı ama sen yeni yemek yedin. Ne cevap verirsin?",
  ),
  Question(
    QCat.aile,
    "Babaannen sana 'çok zayıflamışsın' mesajı attı. Ne cevap verirsin?",
  ),
  Question(
    QCat.aile,
    "Aile grubunda kimin evinde toplanılacağı konuşuluyor ve sırayı sana getirdiler. Ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Kuzenin seni aile grubunda bebek fotoğrafınla etiketledi. Ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Annen 'bu kız/oğlan kim?' diye senin fotoğrafını ekran görüntüsüyle attı. Ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Babana bilgisayarın neden yavaş olduğunu telefonla anlatmaya çalışıyorsun. Mesajın ne olur?",
  ),
  Question(
    QCat.aile,
    "Aile tatili planında herkes aynı otelde kalmak istiyor, sen değil. Ne yazarsın?",
  ),
  // --- Flört
  Question(
    QCat.flort,
    "İlk buluşmadan sonra 'nasıldı' diye ilk mesajı atman gerekiyor. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Hoşlandığın kişi mesajını 'görüldü' bıraktı ve hikâye paylaştı. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Sevgilin 'beni ne kadar seviyorsun' diye sordu. Tek cümle hakkın var. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Yanlışlıkla sevgiline atacağın mesajı annene attın. Annene ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Eski sevgilin 'nasılsın, uzun zaman oldu' yazdı. Ne cevap verirsin?",
  ),
  Question(
    QCat.flort,
    "Hoşlandığın kişi 'film önerin var mı?' diye sordu. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Buluşma yerinde bekliyorsun ve karşı taraf 'park yeri arıyorum' dedi. Kırk dakika oldu. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Sevgilinle yıl dönümünüzü unuttun ve o hatırlattı. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Flört uygulamasında profilinde 'kendini üç kelimeyle anlat' soruyor. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Hoşlandığın kişi arkadaşlarıyla fotoğraf attı ve 'hangimiz daha güzel' diye sordu. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Sevgilin 'bu akşam ne yiyelim' dedi ve her öneriyi reddetti. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Hoşlandığın kişiye yanlışlıkla sesli mesajda kendi kendine konuşmanı gönderdin. Ne yazarsın?",
  ),
  // --- Günlük aksilik
  Question(
    QCat.gunluk,
    "Market kasasında kartın reddedildi ve arkanda uzun bir kuyruk var. Gruba ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Asansörde komşunla mahsur kaldın ve telefon çekiyor. Gruba ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Kuaför 'biraz kısa olmuş ama yakışmış' dedi. Arkadaşına ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Ev anahtarını içeride unuttun ve kapı kapandı. Ev arkadaşına ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Otobüste uyuyakaldın ve son durakta uyandın. Gruba ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Taksici navigasyonu dinlemiyor ve fiyat iki katına çıktı. Gruba ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Beyaz tişörtüne kahve döktün ve on dakika sonra sunumun var. Ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Telefonun suya düştü ve pirinç kasesinde. Arkadaşının telefonundan ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "İnternet faturası iki katı gelmiş. Müşteri hizmetlerine ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Yolda karşına çıkan kişiye el salladın ama sana değilmiş. Gruba ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Online sipariş ettiğin kazak bebek bedeninde geldi. Gruba ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Bisiklet yolunda yürürken biri sana zil çaldı. Gruba ne yazarsın?",
  ),
  // --- Gece modu
  Question(
    QCat.gece,
    "Saat 02.00 ve eve dönüş için kimse taksi paylaşmak istemiyor. Gruba ne yazarsın?",
  ),
  Question(
    QCat.gece,
    "Sabaha karşı eski sevgiline yazmak üzeresin. Arkadaşın telefonunu aldı. Ona ne yazarsın?",
  ),
  Question(
    QCat.gece,
    "Gece yarısı acıktın ve tek açık yer kokoreççi. Gruba ne yazarsın?",
  ),
  Question(
    QCat.gece,
    "Partide çalan şarkıyı DJ'e değiştirtmek istiyorsun. Notuna ne yazarsın?",
  ),
  Question(
    QCat.gece,
    "Sabah 9'da toplantın var ve saat 4'te hâlâ dışarıdasın. Kendine ne yazarsın?",
  ),
  Question(
    QCat.gece,
    "Arkadaşın karaokede üçüncü kez aynı şarkıyı istedi. Ona ne yazarsın?",
  ),
  Question(
    QCat.gece,
    "Gece dışarıdan dönünce annenin 'uyumadım, bekliyorum' mesajını gördün. Ne yazarsın?",
  ),
  Question(
    QCat.gece,
    "Arkadaşın sabaha karşı gruba 'sizi çok seviyorum' yazdı. Ne cevap verirsin?",
  ),
  Question(
    QCat.gece,
    "Mekanda biri seni tanıdık sandı ve on dakikadır konuşuyor. Gruba ne yazarsın?",
  ),
  Question(
    QCat.gece,
    "Sabah uyanınca gece attığın mesajları gördün. Gruba ne yazarsın?",
  ),
  Question(QCat.gece, "Gece 1'de 'son bir mekan' teklifi geldi. Ne yazarsın?"),
  Question(
    QCat.gece,
    "Parti bitti ve ev sahibi 'kimse gitmesin' diyor. Gruba ne yazarsın?",
  ),
  // --- karışık ekler
  Question(
    QCat.arkadas,
    "Arkadaşın astroloji yüzünden seninle konuşmayacağını söyledi. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Grupta herkes yeni telefonunu övüyor ve seninki beş yaşında. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın 'bana dürüst ol' dedi ve yazdığı şiiri attı. Ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Okul grubunda öğretmen yanlışlıkla kendi tatil fotoğrafını attı. Ne yazarsın?",
  ),
  Question(
    QCat.is_,
    "İş yerinde doğum günün unutuldu ve herkes başka birini kutluyor. Ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Annen 'telefonu kapatma, şarjın bitmesin' diye on dakikadır konuşuyor. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Hoşlandığın kişi 'ne zaman müsaitsin' diye sordu ve takvimin bomboş. Ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Spor salonunda ilk günün ve makinenin nasıl çalıştığını bilmiyorsun. Arkadaşına ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Bakkal sana 'en son ne zaman geldin, unuttum seni' dedi. Gruba ne yazarsın?",
  ),
  Question(
    QCat.gece,
    "Saat 03.30 ve buzdolabında sadece turşu kaldı. Gruba ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Arkadaşın 'kim gelmek ister' diye sordu ama davet ettiği yer düğün. Ne yazarsın?",
  ),
  Question(
    QCat.arkadas,
    "Grupta bir yıl önceki utanç verici fotoğrafın 'anı' olarak paylaşıldı. Ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Sınavda yanındaki kişi kopya istediğini işaret ediyor. Çıkınca ona ne yazarsın?",
  ),
  Question(
    QCat.okul,
    "Proje grubunda biri son gün 'ben de katkı sağlayayım' dedi. Ne yazarsın?",
  ),
  Question(
    QCat.is_,
    "Toplantıda 'herkesin fikrini alalım' denildi ve söz sana geldi, dinlemiyordun. Ne yazarsın?",
  ),
  Question(
    QCat.aile,
    "Kuzenin aile grubunda 'kim bana borç verebilir' diye sordu. Ne yazarsın?",
  ),
  Question(
    QCat.flort,
    "Sevgilin telefonunda kendi adının 'Patates' olarak kayıtlı olduğunu gördü. Ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Apartman yöneticisi aidatı yüzde yüz artırdığını grupta duyurdu. Ne yazarsın?",
  ),
  Question(
    QCat.gunluk,
    "Kargo takip uygulaması paketin 'Almanya'da' olduğunu söylüyor. Gruba ne yazarsın?",
  ),
  Question(
    QCat.gece,
    "Sabaha karşı arkadaşın 'ben artık yeni bir insanım' diye gruba yazdı. Ne cevap verirsin?",
  ),
];

/// Geriye dönük uyumluluk: yalnızca metinler.
final List<String> kQuestions = [for (final q in kQuestionBank) q.text];
