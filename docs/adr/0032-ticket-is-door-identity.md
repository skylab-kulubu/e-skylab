# Ticket is door identity; Event QR Walk-in is apply

> **Güncelleme (2026-12-22):** kapı kimliği yalnız etkin bilettir; bekleyen ve iptal edilmiş bilet kapıdan geçirmez. Kapı düzeni seçilmezse otomatiktir (sondaki iki ek).

Capacity and the door read the Ticket. A skyforms response is extra fields, not door proof: Member apply writes the Ticket first, then the form row is kept in sync. Event QR stays an attendee-scanned join poster (CONTEXT). No Ticket yet → Walk-in Apply (Ticket assigned; no ticket mail, or “already checked in” if that moment also wrote Check-in). Check-in is still Oturum QR or staff SkyPass / Ticket QR. Staff do not scan the poster. Rejected: form-only registration as a door pass; Event QR as a staff door credential.

## Ek: iki kapı düzeni (2026-11-22)

Karar (Yusuf, 2026-11-22; ADR-0082). Etkinliğin kapı düzeni (`entryMode`) görevli okutmasının ne yazdığını belirler.

- **`per_session` (varsayılan):** yukarıdaki kural aynen geçerli; görevlinin SkyPass ya da Ticket QR okutması o oturuma Check-in yazar.
- **`venue`:** görevlinin okutması o güne Alana giriş (Venue entry) yazar, Check-in yazmaz. Check-in yalnız katılımcının okuttuğu Oturum QR'ı ve masayla gelir. Alana giriş yoklama değildir, sertifikada sayılmaz.
- **Oturum QR'ı döner ve imzalıdır, bilet yazmaz.** Biletsiz kişinin bilet alma yolu yine Walk-in'dir (Event QR).

## Ek (2026-12-22): kapı kimliği yalnız etkin bilettir

Biletin artık bir durumu var: etkin, bekleme listesinde ya da iptal ([ADR-0109](0109-a-ticket-has-a-status-a-full-event-has-a-waiting-list-that-moves-by-itself-and-holders-are-reminded-the-evening-before.md)). "Bilet kapı kimliğidir" kuralı yalnız etkin bilet için geçerlidir. Bekleyen ve iptal edilmiş bilet kapıda bulunur ama reddedilir; görevli nedenini görür. İkisi de kontenjanı doldurmaz.

## Ek (2026-12-22): seçilmeyen kapı düzeni otomatiktir

`per_session` artık varsayılan değildir: düzen seçilmezse canlı oturumu olmayan etkinlik `venue`, olan `per_session` çalışır ([kapı düzeni kendiliğinden belirlenir](0110-a-door-scan-mails-the-attendee-as-transactional-mail-and-only-the-organizer-turns-it-off.md)).
