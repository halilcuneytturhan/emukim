# EmuKim 1.0: App Review notu

App Store Connect → sürüm sayfası → **App Review Information → Notes** alanına
aşağıdaki İngilizce metnin tamamı yapıştırılır (4000 karakter sınırının altında).
"Sign-in required" işaretlenmez: uygulamada hesap yok.
Attachment olarak 2-3 dakikalık ekran kaydı eklenir (bkz. en alttaki liste). Kayıt gerçek iPhone'da, güncel iOS'ta çekilir ve uygulamanın açılışıyla başlar. Yüklemeden önce baştan sona izlenir.

---

```
EmuKim is an original Turkish party card game ("Bunu kim yazdı?" = "Who wrote this?"). No account, no sign-in, no in-app purchases, no paid content, no tracking. It shows non-personalized Google AdMob ads (section 5). Everything except online play can be fully tested on a single device without internet; see section 2.

1) PURPOSE AND AUDIENCE
A social guessing game for groups of 3-6 friends or family members (general audience, Turkish speakers). Everyone answers the same everyday situation card, the answers are shuffled, and players guess who wrote which answer. The concept, 150 situation cards, artwork and code are our own work.

2) HOW TO TEST (no login needed, works offline on one device)
- Tap the "Oyna" (Play) button. The app asks the three players for their names one by one (or tap "İsimsiz oyna" to play without names); each player can also pick an animal avatar. One tester can play all players by passing the phone to themselves.
- Each player taps "Benim!" (It's me), writes an answer and taps "Gönder" (Send). Then each player taps the picture of who they think wrote each answer. Results and scores follow; in the last of 3 rounds each player secretly imitates another player.
This mode covers all game features without internet (ads need a connection).

3) ONLINE MODE ("Online oyna")
Each player joins a private room on their own phone with a 6-digit code or an invite link. The app signs in anonymously; no email, phone number or real name is collected. A full online match needs 3 phones. On a single device a room can be created and the online rules dialog, the lobby, the room code, invite sharing and the report/block (flag) menu can be seen. We can provide a screen recording of a full online match on request.

4) USER-GENERATED CONTENT SAFEGUARDS
Nicknames and answers in online rooms are visible only to players in the same private room.
- Terms of use with zero tolerance for objectionable content must be accepted before joining online play for the first time: https://halilcuneytturhan.github.io/emukim/terms.html
- Automatic filter: offensive words are blocked on submit and masked on display.
- Report: the flag icon at the top of every online screen reports a player with a reason. Reports are stored with a copy of the content and reviewed within 24 hours; offending content is removed and the user is blocked.
- Block: from the same flag icon; a blocked player's nickname and answers are hidden.
- The room host can remove players from the lobby.
- Rooms and all their content are deleted automatically after 24 hours of inactivity.

5) EXTERNAL SERVICES
Supabase (database, anonymous authentication and realtime) is used only for online rooms. Google AdMob shows non-personalized ads only (no IDFA, no App Tracking Transparency prompt, max rating PG): a full-screen ad after every second finished match at most, never during a round; and an optional rewarded ad on the result screen ("Reklam izle, 1 tur daha" = watch an ad, play 1 extra round). The button appears only when an ad is loaded; closing the ad early gives no reward and blocks nothing.
No AI services, no analytics, no payment processors.

6) REGIONAL DIFFERENCES
None. The app works the same in every region where it is available. The app is in Turkish.

7) REGULATED CONTENT AND LICENSES
The app does not operate in a regulated industry. All cards and artwork are original. Fonts: Podkova, Coustard and Kalam (SIL Open Font License 1.1). Sound effects are edited from CC0 and MIT licensed recordings.

DATA AND PRIVACY
Offline mode stores game data only on the device. Home screen > shield icon at the top right ("Gizlilik ve veriler", Privacy and data) offers "Bu telefondaki verileri sil" (delete data on this phone) and "Online verilerimi sil" (delete my online data, including the anonymous account). Privacy policy: https://halilcuneytturhan.github.io/emukim/privacy.html

CONTENT
Everyday humorous situations (friends, family, school, work). No sexual content, violence or gambling.

Contact: m.oglu34@icloud.com
```

---

## Ekran kaydı (Attachment)

iPhone'da Denetim Merkezi → Ekran Kaydı. Uygulamayı silip yeniden kur, ilk
açılıştan başla. Ses gerekmez.

1. Açılış → Ana ekran.
2. Oyna → isimleri yaz → bir tur yaz, tahmin et, sonuçları göster.
3. Online oyna: takma ad → **kurallar penceresi** → Kabul ediyorum → oda kur.
   Diğer 2 telefonla koda katıl, maçı başlat, bir tur oyna.
4. Bayrak simgesi → bir oyuncuyu **Şikâyet et** → sebep seç → "Şikâyetin alındı"
   → **Engelle**; engellenen oyuncunun adının "Engellenen oyuncu" olduğunu göster.
5. Bir cevaba küfür yazıp gönder → "uygunsuz ifade" uyarısını göster.
6. Ana ekran → sağ üstteki kalkan simgesi → iki silme butonunu göster.

## Gönderimden önce

- [ ] Supabase projesi açıldı, 0001-0006 migration'ları çalıştı, anonim giriş açık.
- [ ] Codemagic `emukim_supabase` grubunda URL ve anahtar var.
- [ ] Online maç 3 telefonda baştan sona denendi, şikâyet `reports` tablosuna düştü.
- [ ] Yaş derecelendirmesi: alkol referansı "Infrequent/Mild", kullanıcı içeriği var.
- [ ] Privacy Policy URL, Support URL girildi; AB ve Çin listeden çıkarıldı.
