# Announcements are CMS News

Club duyurular are the CMS `News` collection (`cms-backend`, `/cms/collections/News`), not a core-API resource. Superadmin will create and edit News through the CMS API (via Traefik). Core Go does not grow an announcements module. Sites may later render the same collection; inscribed in-page edit remains for site copy and Teams.

## Ek (2026-12-02): News'in iş akışı core'dadır (ADR-0099)

- **"Announcements are CMS News" aynen.** Yayımlanmış haber ve duyuru CMS'in News koleksiyonundaki kayıttır; siteler, SkyApp ve SkyNotify onu CMS'ten okur.
- **"Core Go does not grow an announcements module" daralır.** core News'in iş akışını tutar: taslak, sürüm, onay, denetim, zamanlama ve CMS'e yayımlama. Yayın deposunu ve herkese açık okumayı tutmaz; ikisi CMS'te kalır.
- **News'i CMS API'siyle doğrudan yazan ekran kalkar.** İnsanlar News'i yönetim panelinde core üzerinden yazar; CMS'e yalnız core'un yayıncısı yazar.
