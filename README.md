# EmuKim — “Bunu kim yazdı?”

Türkçe mobil parti kart oyunu (Flutter, Android + iOS). 3–6 kişi, 3 tur; son tur **Taklit** turu.

- **Tek telefonda oyna**: tamamen internetsiz. Kapalı devir ekranları, geri tuşu koruması, arka plana alınınca gizli ekranın kapanması ve kaldığı yerden devam.
- **Online oyna**: Supabase (anonim Auth + Postgres RPC + Realtime). Oyun durumu, süreler ve puanlama sunucuda; oda sahibinin telefonu sunucu değildir.

## Çalıştırma

Flutter 3.50 / Dart 3.14 ile geliştirildi.

Windows PowerShell, Android:

```powershell
flutter pub get
flutter run -d android
# online modla:
flutter run -d android --dart-define=SUPABASE_URL=https://PROJE.supabase.co --dart-define=SUPABASE_ANON_KEY=ANON_VEYA_PUBLISHABLE_ANAHTAR
```

macOS, iPhone (Xcode + CocoaPods kurulu olmalı):

```bash
flutter pub get
open -a Simulator   # ya da USB ile bağlı iPhone
flutter run -d ios --dart-define=SUPABASE_URL=https://PROJE.supabase.co --dart-define=SUPABASE_ANON_KEY=ANON_VEYA_PUBLISHABLE_ANAHTAR
```

Anahtarlar verilmezse uygulama çalışır, online girişte yapılandırma mesajı gösterir.

## Online modu kendi Supabase projende açmak

1. Supabase'de yeni bir proje oluştur.
2. **Migration'ları sırayla uygula** (SQL Editor'a yapıştır ya da `supabase db push`):
   - `supabase/migrations/20261129000001_emukim_core.sql` (tablolar, RLS, RPC'ler, Realtime yayını)
   - `supabase/migrations/20261129000002_emukim_questions.sql` (ilk 46 kart)
   - `supabase/migrations/20261129000003_emukim_v2.sql` (kategoriler, 3/5/7 tur, en komik oylaması, oyuncu çıkarma, tekrar oyna)
   - `supabase/migrations/20261129000004_emukim_questions_v2.sql` (150 kart + kategoriler)
   - `supabase/migrations/20261129000005_emukim_v3.sql` (online kendi kartlar, sunucu zamanlayıcısı, eski oda temizliği, verilerimi sil, özel Realtime kanalı)
   - `supabase/migrations/20261201000006_emukim_reports.sql` (oyuncu şikâyeti: `reports` tablosu, `report_player`; yönetici için `delete_user_content`)
3. **Anonim girişi aç**: Dashboard → Authentication → Sign In / Providers → *Allow anonymous sign-ins* açık.
4. **Realtime**: migration `rooms` ve `room_players` tablolarını `supabase_realtime` yayınına ekler. Database → Publications'ta göründüğünü kontrol et. Uygulama oda kanalına **özel (private)** katılır; Realtime → Settings'te "Allow public access" kapatılabilir, yetkiyi 0005'teki `realtime.messages` politikaları verir.
5. **Zamanlayıcı (önerilir)**: Integrations → Cron (pg_cron) eklentisini aç, sonra 0005'i yeniden çalıştır. Böylece odada açık uygulama kalmasa bile süreler sunucuda ilerler ve 24 saatlik odalar silinir. pg_cron yoksa oyuncuların uygulamaları süreleri ilerletmeye devam eder.
6. Flutter'a yalnızca **herkese açık** iki değeri ver: `SUPABASE_URL` (Project Settings → API → Project URL) ve `SUPABASE_ANON_KEY` (anon / publishable key). `service_role` / secret anahtarı **asla** uygulamaya koyma.

## Özellikler

- Tek sayfalık ana ekran: oyuncuların kocaman hayvan resimleri ve **OYNA**. İlk Oyna'da isimler sırayla sorulur ve hatırlanır; herkes 12 hayvandan birini seçer, + ile 6 kişiye kadar
- Ayar yok: 3 tur, son tur Taklit ("Panda gibi yaz!"); Gece modu dışındaki tüm kartlar
- Her ekranda tek iş: telefonu ver → yaz → resme dokunarak tahmin et → tek tek aç → puanlar
- Konfeti, ses ve titreşim (kapatılabilir), en çok yanıltan cevabı paylaşma
- Online: lobide herkes kendiliğinden hazır, emoji tepkileri, oyuncu çıkarma, aynı odada tekrar oyna
- Açılış animasyonu EMU ailesiyle aynı dilde (`lib/screens/splash_screen.dart`)
- Davet bağlantısı: `emukim://katil/123456` (uygulama yüklüyse katılma ekranını kod dolu açar)
- Gizlilik ve veriler ekranı: telefondaki verileri silme, online verileri ve anonim hesabı silme (`PRIVACY.md` taslağı)
- Android şekilli simge (adaptive icon) ve açılış ekranı

## Mimari

| Yol | İçerik |
| --- | --- |
| `lib/game/rules.dart` | Kurallar: Taklit dağıtımı, puanlama, kazanan, en çok yanıltan cevap |
| `lib/game/offline_game.dart` | Tek telefon maç durumu + kalıcılık |
| `lib/game/questions.dart` | Durum kartları (sunucu seed'i buradan üretilir: `python3 tool/gen_questions_sql.py`) |
| `lib/online/online_service.dart` | Supabase RPC + Realtime istemcisi |
| `lib/feedback/sfx.dart` | Ses/titreşim (`assets/sounds`, gerçek kayıt; `tool/ses/emukim.py`, kaynaklar `tool/ses/KAYNAK.md`) |
| `lib/widgets/faces.dart` | Oyuncu resimleri (`assets/faces`, özgün 3B; `tool/render_faces.py` ile Blender'dan), alanı dolduran ızgara, sığan en büyük yazı |
| `lib/theme/palette.dart` | Görünüm: yeşil çuha masa, karton kartlar, baskı mürekkepleri, köşesi oyuk etiket düğmeler |
| `lib/widgets/glyphs.dart` | Oyunun kendi çizdiği işaretler (hazır ikon paketi kullanılmaz) |
| `lib/widgets/surfaces.dart` | Çuha, oyun kartı, kart sırtı, kareli kâğıt |
| `lib/widgets/` | Ortak düğme/sayfa, oyun ekranı parçaları |
| `supabase/migrations/` | Şema, RLS ve sunucu fonksiyonları |

Gizlilik: `answers`, `guesses`, `imitation_targets`, `room_questions` tablolarında istemciye hiçbir RLS politikası yoktur. İstemci yalnızca `get_state` RPC'si ile kendi görmeye yetkili olduğu veriyi alır: tahmin aşamasında kartlar yalnızca rastgele `card_id` + metindir (yazar, sıra, zaman yok; kendi kartı hariç), Taklit hedefi yalnızca kendi hedefidir, başkalarının tahminleri ve yazarlar ancak puanlamadan sonra `round_reveals` ile açılır. Aşama geçişleri oda satırı `FOR UPDATE` kilidi + beklenen aşama kontrolüyle idempotenttir; `round_reveals` birincil anahtarı ve `guess_locks` çift puanlamayı engeller.

## Testler

```bash
flutter analyze
flutter test                      # kurallar, offline maç, ekran akışı (küçük ekran + klavye)
supabase/tests/run_local.sh       # yerel PostgreSQL 16 ile migration + sunucu testleri
```

## Lisanslar

Yazı tipleri: Podkova, Coustard ve Kalam, SIL Open Font License 1.1 (`assets/fonts/OFL-*.txt`).
