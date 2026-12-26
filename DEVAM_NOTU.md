# EmuKim: devam notu (23 Aralık 2026)

## Nerede kaldık
Sade sürüm, yeni logo ve 22 Aralık online düzeltmeleri main'de. Hepsi birleşik haldeyken `flutter analyze`
temiz, testlerin hepsi geçti. **Yeni build (Codemagic #2, build
numarası 102, commit 8bfe6ca) 22 Aralık'ta yeşil bitti, TestFlight'ta ve 1.0 sayfasında seçili.** 23 Aralık'ta
iPhone'da online maç (1 telefon + 2 sanal oyuncu, 3 tur) sorunsuz bitti. **1.0 (102) 23 Aralık 01:15'te App Store
incelemesine gönderildi, durum: Waiting for Review.** Onaylanınca elle yayınlanacak.

Gizlilik metni 1.2 (reklamlı, 22 Aralık) canlı sitede. Site `halilcuneytturhan/halilcuneytturhan.github.io` reposunun
`emukim/` klasöründen yayınlanır; `docs/site/` değişince 3 dosya oraya da kopyalanıp push edilir.
Uygulama içi gizlilik ekranı da aynı metne göre güncel.

## Sıradaki adımlar
0. **102'de eksik bulundu (23 Aralık):** uygulama içinde gizlilik politikası bağlantısı yok (App Store 5.1.1 ister). Kod
   düzeltildi (`lib/widgets/legal_links.dart`: gizlilik ekranı + online kurallar penceresi). Kullanıcı kararı: 102
   incelemede kalsın. Ret gelirse ya da ilk güncellemede bu düzeltmeyle yeni build al (düğmeler iPhone'da denenmedi).
1. Reklam: iPhone'da (102) hiç çıkmadı. 23 Aralık'ta AdMob'da EmuKim 24 istek, %0 eşleşme gösteriyordu: istek gidiyor, Google
   reklam vermiyor ("Sınırlı reklam sunumu", mağaza kaydı yok). Yayından sonra mağaza kaydını bağla, onaylanınca yeniden bak.
   Marketing URL 23 Aralık'ta girildi (kök adres); AdMob `app-ads.txt` dosyasını oradan bulur.
2. Online maç tamam (23 Aralık). Denenmeyen: 3 gerçek telefon ve şikâyetin `reports` tablosuna düşmesi.
3. Apple'ın cevabını bekle (Apple "48 saate kadar" diyor). Onay gelirse App Store Connect → 1.0 → Release this version.
4. İnceleme sürerken yeni build seçilmez, metin değiştirilmez.
   Ekran kaydı şart değil: inceleme notu 5 Aralık'ta kayıtsız gönderime göre düzeltildi, "istenirse veririz"
   diyor. Çekilecekse liste aynı dosyanın sonunda.
5. Ret gelirse Resolution Center mesajının tamamı Claude'a verilir; yeniden gönderirken "Reply to App Review"
   ile cevap da yazılır.
6. Onaydan sonra: şikâyetleri takip et (Supabase → Table Editor → `reports`),
   haklı şikâyette `select public.delete_user_content('<id>');`.

## Reklam (22 Aralık 2026)
- Kod `lib/ads/ads.dart`. AdMob uygulaması "EmuKim: Bunu Kim Yazdı?" (iOS, `~6986001047`); birimler: geçiş
  `emukim_ios_mac_sonu_gecis`, ödüllü `emukim_ios_ek_tur_odullu`. Gerçek kimlik yalnız release'de, diğerlerinde test.
- Geçiş: yalnız maç bitince sonuç ekranından ayrılırken, 2 maçta bir, en az 3 dk arayla. Tur sırasında reklam yok.
- Ödüllü: sonuç ekranında "Reklam izle, 1 tur daha" (tek telefonda, maç başına bir kez; reklam hazır değilse düğme
  görünmez; izleyen maçta geçiş reklamı çıkmaz). Online'da ek tur yok.
- Kişiselleştirilmemiş istek, ATT izni yok, en çok PG içerik. Android kimlikleri TEST (AdMob'da Android açılmadı).
- Yayından sonra: AdMob → uygulama ayarları → App Store kaydını bağla (o zamana kadar "Sınırlı reklam sunumu").
- İkon: EmuLabs/Açık Artırma düzeni, aksesuarlı karakterler. `python tool/make_icon.py` (Blender gerekmez).
- Codemagic yeni hesapta: emukim eklendi, build numarası sayaç + 100. İmza profili "EmuKim App Store 2"
  (eski "EmuKim App Store" profili eski sertifikaya bağlı, Codemagic'ten çıkarıldı; build #1 bu yüzden düşmüştü).

## 26 Aralık 2026: yeni görünüm
- Yeşil çuha masa, basılı oyun kartları, kareli kâğıda yazılmış cevaplar, köşesi oyuk etiket düğmeler. Yazı tipleri
  Podkova, Coustard, Kalam; ikonlar `lib/widgets/glyphs.dart`. Kurallar ve sunucu değişmedi.
- Aşağıdaki 21 Aralık görünüm notları (lacivert zemin, cam yüzey, balon) ve `docs/ekranlar` artık eski.
- Mağaza görüntüleri yenilendi (`tool/magaza_goruntuleri_test.dart`), App Store Connect'e yüklenmedi.

## 21 Aralık 2026: çok sade sürüm
- Ana ekran tek sayfa: hayvan resimleri + OYNA. Deste, kurallar, istatistik, maç ayarları, kendi kartlar,
  en komik oylaması ve rozetler kaldırıldı. Sunucuda değişiklik yok (kullanılmayan RPC'ler duruyor).
- Açılış EmuAstro ile aynı dilde: EMU → yay → KİM, arkada "?" ve yazıyor balonlu çark.
- Uygulama ikonu EmuLabs düzeninde (üstte karakterler, altta EMU + KİM): `tool/make_icon.py`. EMU işareti (harfler + yay) orijinaldir, değiştirilmez.
- Görünüm: karakterler, soru işareti ve taç Blender render'ı (`tool/render_faces.py` → `assets/faces/*.webp`), logodaki hamur
  dokusunda; lacivert gradyan zemin, cam yüzeyler, krem ana düğme ve mesaj balonu. Pano: `docs/ekranlar/00_pano.png`.
- İsimler: oyuncu adı her ekranda krem etikette. 12 hayvan var, herkes kendininkini seçer. Online'da hayvan,
  takma adın başında emoji olarak gider ("🦊 Ece", `lib/online/face_nick.dart`); sunucuda değişiklik yok.
- 22 Aralık kontrolü: online maçta çıkış düğmesi, odadan atılınca yeni odaya girememe hatası, süre biterken yazılan
  cevabın kendiliğinden gitmesi, uygulama dili Türkçe bildirimi (Info.plist), okunmayan düğme yazıları düzeltildi.
- Mağaza görüntüleri (`store_assets/`) ve metinleri (`docs/`) yeni tasarıma göre yenilendi.

## Bitenler (4 Aralık itibarıyla)
- Kod: bundle ID `com.emukim.app`, iPhone'a özel (iPad kapalı), gizlilik
  manifesti, şifreleme beyanı, ses ambient (sessiz anahtarına uyar).
- Online güvenlik (App Store 1.2): küfür filtresi, bayrak simgesinden
  şikâyet/engelle, ilk girişte kurallar onayı, lobide oyuncu çıkarma.
- Supabase: proje `jegwjhtasltpzlkajwve`, migration 0001-0006 kurulu,
  kontrol sorgusu ok, anonim giriş açık.
- Codemagic: `emukim_supabase` grubu (URL + anon key), build 2 (1.0.0) yeşil,
  TestFlight'ta. Online mod iki telefonla denendi, çalışıyor.
- Web: https://halilcuneytturhan.github.io/emukim/ (destek), `privacy.html`,
  `terms.html`. Fiyat ifadeleri ("ücretsiz") kaldırıldı.
- App Store Connect:
  - App Information: ad "EmuKim: Bunu Kim Yazdı?", kategori Games → Word + Board,
    Content Rights "No", yaş derecelendirmesi 13+ (alkol Infrequent, UGC Yes).
  - App Compliance: Çin ve DSA uyarıları için bir şey yapılmadı
    (Çin ve AB listeden çıkarıldı).
  - Pricing and Availability: Free, 147 ülke (AB 27 + Çin hariç).
  - App Privacy: User ID + Other User Content (linked) ve reklam için Device ID, Product Interaction,
    Advertising Data (not linked); tracking No, yayınlandı.
  - 1.0 sayfası (eski tasarımla dolduruldu, yenilenecek): 7 ekran görüntüsü (`store_assets/iphone_6.3`, 1206x2622),
    Promotional Text, Description, Keywords, Support URL, Copyright, Build 2,
    iletişim bilgileri, Notes (`docs/APP_STORE_INCELEME_NOTU.md`) girildi.

## Kararlar
- 1.0 ücretsiz, satın alma yok, az reklamlı (kullanıcı kararı, 22 Aralık). Abonelik 1.1'de düşünülecek.
  Bu sürümle hiçbir IAP ürünü incelemeye gönderilmez.
- Bundle ID'ler her EMU uygulamasında `com.<app>.app`.
