# EmuKim 1.0: App Review notu

App Store Connect → sürüm sayfası → **App Review Information → Notes** alanına
aşağıdaki İngilizce metnin tamamı yapıştırılır (4000 karakter sınırının altında).
"Sign-in required" işaretlenmez: uygulamada hesap yok.
Attachment olarak 2-3 dakikalık ekran kaydı eklenir (bkz. en alttaki liste).

---

```
EmuKim is a Turkish party card game ("Who wrote this?"). No account, no sign-in, no ads, no in-app purchases, no tracking.

HOW TO TEST ON A SINGLE DEVICE (no internet needed)
1. Open the app and tap "Tek telefonda oyna" (Play on one phone).
2. Enter 3 player names (for example A, B, C) and start. The game needs at least 3 players; one tester can play all of them by passing the phone to themselves.
3. Each player privately writes a funny answer to the situation card, then everyone guesses who wrote which answer. Scores are shown after every round; the last round is the "Taklit" (imitation) round.
This mode is fully offline and covers all game features.

ONLINE MODE ("Online oyna")
Players join a private room with a 6-digit code or an invite link (each player on their own phone). The app signs in anonymously (Supabase anonymous auth); no email, phone number or real name is collected. Because a match needs 3 players, a full online match cannot be played on a single device; the attached screen recording shows it with 3 phones. A room can be created and the lobby, room code and invite sharing can be seen on one device.

USER-GENERATED CONTENT SAFEGUARDS (Guideline 1.2)
Nicknames, answers and custom cards written in online rooms are visible only to players in the same private room. Safeguards:
- Terms of use with zero tolerance for objectionable content must be accepted before joining online play for the first time: https://halilcuneytturhan.github.io/emukim/terms.html
- Automatic filter: offensive words are blocked on submit and masked on display.
- Report: the flag icon at the top of every online screen lets a player report another player with a reason. Reports are stored on our server together with a copy of the reported content and are reviewed within 24 hours; offending content is removed and the user is blocked.
- Block: from the same flag icon; a blocked player's nickname and answers are hidden for the user.
- The room host can remove players from the lobby.
- Rooms and all their content are deleted automatically after 24 hours of inactivity.

DATA AND PRIVACY
- Offline mode stores everything only on the device.
- Home screen > "Gizlilik ve veriler" (Privacy and data) has "Bu telefondaki verileri sil" (delete data on this phone) and "Online verilerimi sil" (delete my online data, which also deletes the anonymous account).
- Privacy policy: https://halilcuneytturhan.github.io/emukim/privacy.html

CONTENT
The cards are everyday humorous situations (messages to friends, family, work). The optional "Gece modu" (night mode) category contains mild references to nightlife such as going out late or "just one beer"; there is no sexual content, violence or gambling.

Contact: m.oglu34@icloud.com
```

---

## Ekran kaydı (Attachment)

iPhone'da Denetim Merkezi → Ekran Kaydı. Uygulamayı silip yeniden kur, ilk
açılıştan başla. Ses gerekmez.

1. Açılış → Ana ekran.
2. Tek telefonda oyna: 3 isim → bir tur yaz, tahmin et, sonuçları göster.
3. Online oyna: takma ad → **kurallar penceresi** → Kabul ediyorum → oda kur.
   Diğer 2 telefonla koda katıl, maçı başlat, bir tur oyna.
4. Bayrak simgesi → bir oyuncuyu **Şikâyet et** → sebep seç → "Şikâyetin alındı"
   → **Engelle**; engellenen oyuncunun adının "Engellenen oyuncu" olduğunu göster.
5. Bir cevaba küfür yazıp gönder → "uygunsuz ifade" uyarısını göster.
6. Ana ekran → Gizlilik ve veriler → iki silme butonunu göster.

## Gönderimden önce

- [ ] Supabase projesi açıldı, 0001-0006 migration'ları çalıştı, anonim giriş açık.
- [ ] Codemagic `emukim_supabase` grubunda URL ve anahtar var.
- [ ] Online maç 3 telefonda baştan sona denendi, şikâyet `reports` tablosuna düştü.
- [ ] Yaş derecelendirmesi: alkol referansı "Infrequent/Mild", kullanıcı içeriği var.
- [ ] Privacy Policy URL, Support URL girildi; AB ve Çin listeden çıkarıldı.
