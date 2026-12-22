# EmuKim: devam notu (4 Aralık 2026)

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
- **Mağaza dosyaları hazır:** yeni ekran görüntüleri `store_assets/`, metinler `docs/`. Kalanlar (elle):
  1. Codemagic → main'den yeni build başlat (build numarasını Codemagic verir, otomatik tetikleme yok).
  2. TestFlight'tan 3 telefonla bir online maç dene (hayvan seçimi yeni).
  3. App Store Connect 1.0 sayfası: eski görüntüleri yenileriyle değiştir, Description ve Notes'u `docs/`'tan
     yapıştır, Build 2 yerine yeni build'i seç. Sonra Save → Add for Review → Submit.

## Nerede kaldık (4 Aralık)
App Store Connect'te 1.0 sürüm sayfası **neredeyse hazır**. Eksik olan tek şey
**ekran kaydı** (App Review Information → Attachment). Kayıt eklenince
**Save → Add for Review → Submit to App Review**.

## Bitenler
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
  - App Privacy: User ID + Other User Content, linked Yes, tracking No, yayınlandı.
  - 1.0 sayfası: 7 ekran görüntüsü (`store_assets/iphone_6.3`, 1206x2622),
    Promotional Text, Description, Keywords, Support URL, Copyright, Build 2,
    iletişim bilgileri, Notes (`docs/APP_STORE_INCELEME_NOTU.md`) girildi.

## Sıradaki adımlar
1. **Ekran kaydı** (gerçek iPhone, uygulamayı silip yeniden kur, açılıştan başla):
   tek telefonda bir tur → online: kurallar penceresi, oda, katılma, bir tur →
   bayrak → şikâyet + engelle → küfürlü cevap uyarısı → Gizlilik ve veriler.
   Ayrıntı: `docs/APP_STORE_INCELEME_NOTU.md` sonu.
   - 3 telefon bulunamazsa nottaki "shown with 3 phones" cümlesi düzeltilecek.
   - Yüklemeden önce baştan sona izle (premium/ücret yazısı, kişisel bildirim yok).
2. Attachment'a yükle, Version Release: **Manually release**, Save.
3. Add for Review → Submit. Ret gelirse Resolution Center mesajının tamamı
   Claude'a verilir; yeniden gönderirken "Reply to App Review" ile cevap da yazılır.
4. Onaydan sonra: şikâyetleri takip et (Supabase → Table Editor → `reports`),
   haklı şikâyette `select public.delete_user_content('<id>');`.

## Kararlar
- 1.0 ücretsiz, reklamsız, satın alma yok. Abonelik/reklam 1.1'de düşünülecek.
  Bu sürümle hiçbir IAP ürünü incelemeye gönderilmez.
- Bundle ID'ler her EMU uygulamasında `com.<app>.app`.
