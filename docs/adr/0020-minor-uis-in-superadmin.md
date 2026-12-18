# Minor product UIs live in superadmin; skyl.app is a redirect host

_Güncelleme (2026-12-08): Hangi ürün ekranının panelde duracağının ölçüsü ADR-0108 ile değişti: yalnız yöneticiyi ilgilendiren ekran panele, ürünün kendi deposunda derlenen bir Panel modülü olarak gelir; üyeyi ilgilendiren ürün ayrı uygulamadır. Kısa linkler ve `skyl.app` kararı aynen geçerlidir._

Authenticated URL shortening (create, my links, moderator list, QR) moves into superadmin. `skyl.app` stays only as the public short-link hostname (Traefik → core 301). We do not deploy `skyl-app-frontend`. Forms, CMS/inscribed, skymail, Place, and the later account center stay their own apps: those are major panels. Kaan’s polish is the superadmin screens in the forms chrome snapshot, not a second skyl.app skin.

This supersedes treating skyl.app as a logged-in site. ADR 0019’s public `skyl-app` OAuth client is unused; superadmin’s client plus `core` `url:*` roles are enough.

## Ek (2026-12-08): panel ekranlarının ölçüsü ADR-0108'dir

Bu ADR "küçük ürün ekranları panelde, büyük paneller ayrı uygulama" diyordu. ADR-0108 ölçüyü ekranın büyüklüğünden kullanıcısına çevirir: yalnız yöneticiyi ilgilendiren ekran panele modül olarak gelir ve ürünün kendi deposunda yazılır; üyeyi ilgilendiren ürün (Forms, SkyMail, Hesap merkezi) ayrı uygulama kalır. Kısa link ekranları core'un panel ekranıdır, ADR-0108'den etkilenmez.
