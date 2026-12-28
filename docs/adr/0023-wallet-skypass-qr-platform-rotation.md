# Wallet SkyPass QR rotates on platform terms, not every open

_Güncelleme (2026-12-28): Aşağıdaki Apple Wallet bölümü (PassKit `webServiceURL` ve yaklaşık 5 dakikalık `exp`) geçerli değil. Apple kartındaki kod sabittir; sondaki eke bakın. Google Wallet bölümü değişmedi._

In-app SkyPass QR still refreshes every open. Google Wallet has no every-open hook; it rotates on-device via `rotatingBarcode` TOTP. Period is 60 seconds (`periodMillis` 60000) — Google's generic and event-ticket prose is “typically every minute”; the how-to's 3-second example is not used for a club card (battery/noise). Optional `PassConstraints.screenshotEligibility=INELIGIBLE` (API allows it; older Wallet may still screenshot). Apple Wallet has no on-device rotate (DTS: rotating QR not supported). PassKit `webServiceURL` is the refresh path so the device can pull a new signed `.pkpass` (documented triggers: APNs when the pass actually changes, plus pull-to-refresh; updates are not guaranteed). Signed barcode `exp` is about 5 minutes as the window if an update did not arrive. Rejected: APNs-pushing a new `.pkpass` every 60 seconds (Apple: don't send unnecessary pushes; they coalesce; battery; iOS can disable automatic updates). Scanner (ADR 0022) accepts either a 60-second Google code or a 5-minute Apple code if unexpired and signed.

## Ek (2026-10-09)

Son cümle Google kodu için geçerli değil. Google Wallet kodu bir TOTP'dir, imzalı değildir; tarayıcı onu cihazda doğrulayamaz. Kod yalnız çevrimiçi doğrulanır, kapıda tek kullanımlıktır ve Queued check-in'e alınmaz (ADR-0022 eki, 2026-10-09). İmzalı ve süresi geçmemişse kabul kuralı Apple kodu için aynen geçerli.

## Ek: Apple Wallet'ta kod sabittir (2026-12-28)

Apple Wallet'taki SkyPass kodu sabit ve imzalıdır, süresi yoktur. Kartın sürdüğüne ve kişinin etkin olduğuna her okutmada core bakar. Bu, yukarıdaki `webServiceURL` ve yaklaşık 5 dakikalık `exp` kararının yerine geçer; 2026-10-09 ekinin son cümlesi de artık geçerli değil.

**Neden.** Apple Wallet'ta telefonda yenilenen barkod yok: `pass.json` alanlarında yok, iOS 27 da eklemedi. Kartı sunucudan güncellemek mümkün ama zamanı garanti değil; 5 dakikalık bir kod kapıda süresi dolmuş çıkabilir. Apple'ın kriptografik yolu NFC'dir; ayrı bir Apple sertifikası ve onaylı terminal ister.

- **Kod.** ES256 JWT, `kid` `aw-e1`, `sub` kart kimliği. Kart kimliği rastgeledir ve kişinin kimliği değildir; kodda ad, e-posta ya da SKY numarası yoktur.
- **Anahtar.** Ticket QR'daki gibi SkyPass anahtarından HKDF ile türetilir. Açık anahtar JWKS'te yayımlanmaz: yalnız imzaya bakan bir kapı, iptal edilmiş kartı da içeri alırdı.
- **Yalnız çevrimiçi** okunur, Queued check-in olmaz (ADR 0022 eki, 2026-12-28).
- **Harcanmaz.** Kod her okutmada aynıdır; ikinci giriş biletin kendi kuralıyla durur.
- **Ekran görüntüsü.** Kopyalanan kod, kişi kartını iptal edene kadar onun adına geçer (oturum başına bir yoklama, günde bir giriş); `sharingProhibited` yalnız paylaş düğmesini kaldırır.
- **İptal.** Kişi kartını bitirince ya da hesabını silince kod hemen geçmez olur; sonraki kart yeni bir kodla gelir. SkyPass anahtarı değişirse herkes kartını yeniden ekler.
- **Güncelleme servisi yok.** `webServiceURL` ve APNs kurulmaz. Adı değişen kişi "Apple Wallet'a ekle"ye yeniden basar; aynı kart yeni adla gelir.
- **Kart yüzü** değişmedi: ad ve SKY numarası, fotoğraf yok (ADR 0024).

Reddedilen: `webServiceURL` ile kısa süreli kod; Apple VAS (NFC). Ayrıntı: core-backend `docs/skypass-apple-wallet.md`.
