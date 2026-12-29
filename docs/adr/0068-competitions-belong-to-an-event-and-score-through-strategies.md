---
status: accepted
---

# Yarışma Event'e bağlı kendi kaydıdır; aşama başına seçilen strateji puanı yalnız eklenen bir defterden hesaplar, sonuç ilanı sürümlüdür; kod çalıştıran judge kurulmaz

core'daki yarışma modeli Java döneminden kaldı. Bir Event'teki her kişi için tek bir puan ve bir "kazanan" bayrağı tutuyor. Takım, aşama, gönderim, jüri, dondurma ve sonuç ilanı yok. Production'da bu tabloda kayıt yok. Kulübün yarışmaları ise farklı biçimlerde puanlanıyor:

- **AGC:** ALGOLAB'ın haftalık etkinliği ve algoritma yarışması; dönem ve yıl puan tablosu var.
- **SKY DAYS CTF:** SKY-SEC'in yarışması. CTFd'de dinamik puanla koşuyor.
- **YıldızJam:** Oyun maratonu, jüri kararıyla sonuçlanıyor.

Hub'daki admin paneli araştırması dış platform kullanmayı önermişti: yarışma Devpost ya da Kaggle'da koşar, bizde yalnız sonuç tutulur.

Karar (Yusuf, 2026-10-12):

1. **Kulübün kendi tam yarışma modülü olur ve her puanlama türünü taşır.** Dış platform önerisi reddedildi.
2. **İlk kullanım AGC'dir.** AGC her hafta bir etkinlik yapar; gelenlere ekip 30, 50, 60 gibi elle puan verir. O dönem ya da yıl boyunca en yüksek puanlılar AGC'nin sitesinde görünür. Bu yüzden ilk dilim elle puan, katılıma bağlı toplu puan, sonuç ilanı ve dönem/yıl sıralamasıdır.
3. **Kod çalıştıran judge kurulmaz** (DOMjudge, CMS, Judge0). Kodu değerlendirilen yarışma dış platformda (ör. Codeforces Gym) yapılır, sonucu içe aktarılır.
4. **CTF ikiye ayrılır.** Büyük CTF'ler (SKY DAYS) SKY-SEC'in CTFd'sinde kalır; sonucu, sertifikası ve arşivi içe aktarmayla bize gelir. Küçük CTF'ler bizde, yerel `ctf` stratejisiyle koşar. Görev altyapısı her durumda SKY-SEC'tedir.
5. **Yüzeyler.** Sonuçlar ana sitede gösterilir; AGC'nin sitesi aynı public uçtan okur. Çevrimiçi gönderim gerekince kendi küçük katılımcı uygulamamız kurulur. sky-app yalnız okur.

Nasıl (spec'ten):

- **Competition, core'da kendi kaydıdır ve bir Event'e bağlıdır.** Owner team, Season, kayıt (Ticket), yetki ve sertifika Event'ten gelir; yarışma sahipliği ayrıca saklanmaz. Bir Event'te birden çok Competition olabilir. Etkinlikler arası toplam (AGC dönemi ve yılı) bir **Series** ile kurulur; Series yalnız ilan edilmiş sonuçları toplar. Yıl Season'dır, dönem seride adlandırılmış bir tarih aralığıdır.
- **Tek model, değiştirilebilir strateji.** Bir Competition'ın bir ya da daha çok **Stage**'i vardır; her Stage'in bir **Scoring strategy**'si ve ona ait bir ayarı olur. Strateji saf bir fonksiyondur: aşamanın defterinden puan, eşitlik anahtarları ve gösterim ayrıntısını hesaplar. Başlangıç stratejileri `manual`, `problems` (ICPC, AtCoder, IOI, sabit ve azalan puan ön ayarları; sonuç içe aktarılır), `rubric` (jüri), `ctf` ve `metric`'tir. Yeni puanlama türü kodda yeni strateji olarak eklenir; çalışma anında eklenti ya da formül dili yoktur. Derece ortak bir sıralayıcıdan çıkar: puan, sonra aşamada yazılı eşitlik zinciri, en sonda aynı derece (1, 1, 3).
- **Defter yalnız eklenir.** Gönderim, hüküm, jüri puanı, içe aktarılan sonuç ve düzeltme silinmez; düzeltme eski satırı gerekçeyle geri alır ve yenisini yazar (Deletion lifecycle, ADR-0042). Puan tablosu her an defterden yeniden hesaplanabilir; defter, puan değişikliklerinin denetim kaydıdır. Puanlar sabit noktalı tam sayıdır.
- **Leaderboard defterin bir görünümüdür:** gizli, canlı, dondurulmuş ya da yalnız yarışmacılara. Dondurma sunucuda uygulanır; public okuma dondurma anından sonraki kaydı hiç hesaba katmaz, organizatör canlı tabloyu görür.
- **Result publication açık bir işlemdir ve sürümlüdür.** Bitiş saatinin geçmesi ya da Event'in bitmesi ilan sayılmaz. İlan değişmez bir anlık görüntü yazar (derece, puan, ödül, ilan anındaki gösterim adı). Düzeltme gerekçeli yeni bir sürümdür; public son sürümü görür.
- **Entrant birey ya da takımdır; üyeleri o Event'in Ticket'larıdır.** Yarışmaya kayıt Event'in kayıt yolundan geçer (Member apply, Guest apply, Event form); yarışma kendi başvuru formunu açmaz. Bir kişi bir yarışmada en fazla bir Entrant'ta olur.
- **Yetki** ADR-0059 modeline uyar; istemci yetki hesaplamaz. Judge (jüri üyesi) yarışmaya atanır, yalnız kendisine atananları görür, kendi takımını puanlayamaz ve başkalarının puanını ilana kadar görmez.
- **Derece sertifikası bir Certificate türüdür.** İlan edilmiş bir sonuçtaki Award'a bağlanır; alıcılar ödül alan Entrant'ın Ticket'larıdır. Şablon çözümünde Award ve Competition bağlaması Event'ten önce gelir (ADR-0038'e ek). Sonuç düzeltilirse etkilenen derece sertifikaları iptal edilip yeniden verilir.
- **Eski model kalkar.** Veri taşınmaz. sky-app'in okuduğu `GET /v1/competitors/me` yanıtı aynı biçimde yeni modelden üretilir ve sky-app yeni uca geçene kadar kalır; öteki `competitors` uçları admin paneli geçince kaldırılır. Event'teki `ranked` ve `prizeInfo` alanları sky-app yazdığı için kalır, ama hiçbir yarışma kuralını etkilemez.

## Consequences

- **Platform sunucusunda ve core'da güvenilmeyen kod çalışmaz** (karar 3). Spec'teki araştırmaya göre her judge ayrıcalıklı bir bileşen ister (root, setuid ya da `--privileged`), adil süre ölçümü de ayrılmış çekirdek ister; Judge0'da 2024'te kritik sandbox kaçışları yayımlandı. Kod yarışmasında kimlik ve veri dış platformda kalır; bizde yalnız içe aktarılan sonuç durur.
- **Yarışmacı ekleme kuralı değişir.** Bugün yarışmacı yalnız aktif Event'e ekleniyor. Artık ekleme yarışmanın durumuna bağlıdır; içe aktarma ve elle puan yarışma kapandıktan sonra ilana kadar yapılabilir. Event durumu ADR-0066'dadır.
- **Yönetim kalıtımı.** Yarışma sahipliği Event'in Owner team'inden türediği için ekip yetki devrinin (ADR-0065) kalıtımı ve sabit kök kuralı yarışmaya kendiliğinden uygulanır; yarışma kodu grup adı eşleştirmesi yazmaz.
- **Yeni Media purpose'lar gelir** (ADR-0052): gönderim dosyası, cevap anahtarı (yalnız organizatör) ve görev dosyası (yalnız yarışmacılar); hepsi private.
- **Kişisel veri (ADR-0062).** "Yoklama ve yarışma geçmişi" ve "Club archive: yayımlanmış kazananlar" satırları geçerlidir. Public tabloda e-posta, Sky no ve okul görünmez. Account erasure ilan edilmiş sonuçtaki adı anonimleştirir, derece ve puan kalır.
- **CTF flag'leri açık metin saklanmaz.** Statik flag'in anahtarlı özeti, regex flag şifreli tutulur. Deneme sayısı sınırlıdır.
- **Strateji katmanı test ağırlıklıdır.** Her ön ayar, kaynağının (ICPC, AtCoder, IOI, Codeforces, CTFd) kural metninden ya da kodundan hesaplanmış altın tablolarla sınanır. Değişmezler ayrıca sınanır: girdi sırasından bağımsızlık, dondurma sonrası kaydın public tabloya sızmaması, geri alınan kaydın sayılmaması.
- **Public puan tablosu kısa ömürlü önbellekle verilir.** Canlılık yoklamayla sağlanır, sunucu itmesi (SSE, websocket) yoktur.
- **AGC'nin sitesi** bugün üç emekli Java ucunu çağırıyor ve üçü de 404 dönüyor; yeni public uca geçer.
- **CONTEXT.md'de değişenler:**
  - Yeni terimler: Competition, Stage, Entrant, Scoring strategy, Leaderboard, Result publication, Award, Series, Competition staff.
  - Certificate: katılım ve derece olmak üzere iki tür.
  - "Competitor" _Avoid_ listesine girer.

## Açık

Yusuf'a soruldu; yarışmanın ilk dilimini bekletmez, cevap gelene kadar spec'in önerisi uygulanır.

- **Event'e bağlılık:** öneri, her yarışma bir Event'e bağlı (yukarıdaki model). Seçenek: bağımsız yarışma, Event isteğe bağlı.
- ~~**Kim yönetir:** öneri, Event'in Owner team'inin Leader'ları (ADR-0065'le üst ekiplerinkiler de), uygulama geneli `competition:manage` rolü, yarışmaya atanmış Competition staff; Owner team'i olmayan Event'te yalnız Privileged (ADR-0018). Bugünkü "ekibin her üyesi" kuralı daralır; kullanım sıfır olduğu için kimse yetki kaybetmez.~~ *Kapandı (Yusuf, 2026-10-12 ve 2026-10-25); bkz. aşağıdaki ek. Kalan sorular ekin "Açık" alt başlığında.*
- **Misafir yarışabilir mi:** öneri, evet, GUEST Ticket'la; çevrimiçi gönderimde hesap açarak (ADR-0063).
- **Public tabloda ad:** öneri, bireyde ad soyad, takımda takım adı ve üyeler; yarışma ayarıyla takma ad; profil fotoğrafı yok. Reşit olmayan katılımcının adının yayımı açık sorudur (veli onayı ya da hiç yayımlamamak).
- **Yeni saklama süreleri:** öneri, flag ve cevap denemeleri etkinlik + 90 gün, gönderim dosyaları etkinlik + 1 yıl (kazananınki arşiv), jüri yorumları etkinlik + 1 yıl. ADR-0062'ye ek olarak yazılır.
- **Rol adı:** öneri, `competitor:manage` Keycloak'ta ve core'un rol sözleşmesinde `competition:manage` olur.
- **Derece sertifikası şablonu:** öneri, yarışma başına tek şablon, ödül adı katmanla yazılır; ödül başına ayrı şablon seçime bağlı.
- **AGC liderine:** dönem tarihleri, seride eşitlik, kimlerin puan alacağı, haftalık etkinlikte Oturum kullanımı.

## Endüstri uygulamasıyla karşılaştırma

**Uyanlar:**
- Aşama ya da görev başına puanlama türü seçimi: CTFd'de görev türü, CMS'de "score type", DOMjudge'da yarışma başına ceza ayarı.
- Dondurma: ICPC, DOMjudge, CTFd.
- Kaggle'ın public/private tablo ayrımı.
- Devpost ve Devfolio'nun jüri ataması, çekilme ve asgari jüri sayısı.
- Eşit puana aynı derece.

**Sapmalar (hepsi):**
1. **Çalışma anında eklenti yok** (CTFd görev türlerini Python eklentisi olarak yükler).
2. **Sonuç ilanı sürümlü** (CTFd'de sonuç canlı tablodur).
3. **Flag'ler açık metin saklanmıyor;** CTFd açık metin saklıyor.
4. **Kod çalıştırılmıyor;** kod yarışması dış platformda.
5. **Katılım Event'in Ticket'larından geçiyor,** platformun kendi hesap sistemi yerine.
6. **Sertifika aynı platformda;** incelenen yarışma ürünlerinde yerleşik sertifika bulunamadı.
7. **Jüri normalleştirme yöntemi ayarda açıkça seçiliyor;** Devfolio yöntemini belirtmiyor.

## Considered Options

- **Dış platform + bizde yalnız sonuç (araştırmanın önerisi):** en az iş; Devpost ve Kaggle öğrenci etkinliğine ücretsiz. Yusuf reddetti (karar 1).
- **Bugünkü `competitors` tablosunu genişletmek:** kişi başına satır modeli takımı ve aşamayı taşımıyor. Kullanım sıfır olduğu için yeniden kurmanın bedeli yok.
- **Her yarışma türü için ayrı modül ve tablolar:** türler kendi içinde sadeleşir, ama ilan, sertifika, yetki, görünürlük ve seri her modülde tekrar eder.
- **Yarışmayı Event'ten bağımsız yapmak:** ikinci bir sahiplik alanı ve bilet dışı sertifika alıcısı gerektirir; kayıt yolu ikiye bölünür. Açık soru.
- **Çalışma anında eklenti ya da formül dili:** incelenmemiş kodu sunucuda çalıştırır ve test edilmesi zor bir yüzey açar. Yeni tür seyrek geliyor; kodda strateji eklemek yetiyor.
- **Puan tablosunu her yazışta güncellenen bir tabloda tutmak:** dondurma, geri alma ve geriye dönük dinamik CTF değeri her yazışta yeniden hesap ister ve iki kaynak ayrışabilir. Defterden hesap ve kısa önbellek bu ölçekte yeterli.
- **DOMjudge'u yarışma günü açılan ayrı bir VM'de kurmak:** spec'in önerisiydi (platform sunucusu dışında, ayrılmış çekirdeklerle). Yusuf judge kurmamayı seçti (karar 3).
- **DOMjudge'u etkinlik uygulamaları projesinde (ADR-0057) barındırmak:** o proje platformla aynı makinede; ayrıcalıklı judgehost veritabanlarının yanında durur, ayrılmış çekirdekler production'la çakışır.
- **Judge0:** yarışma katmanı yok; ayrıcalıklı servisler ve ana makinede cgroup v1 ister; 2024'te kritik sandbox kaçışları yayımlandı.
- **Bütün CTF'leri CTFd'de bırakmak ya da hepsini bize taşımak:** büyük CTF'in altyapısı SKY-SEC'te hazır; küçük CTF için ayrı bir CTFd kurmak gereksiz yük. Yusuf ikisini birden seçti (karar 4).
- **Sonuç ilanını sürümsüz, canlı tutmak (CTFd gibi):** sertifika ve arşiv belli bir sonuca bağlanamaz; düzeltme sessizce olur.

## Ek: yarışmaları kim yönetir; ilk ekip ayarı yarışmacıları kapsar (2026-10-12, 2026-10-25)

"Açık" bölümündeki "Kim yönetir" sorusu iki kararla kapandı.

**Yusuf, 2026-10-12:** "Microsoft tarzı olmalı, panelden yönetebilmeliyiz. Bazen AGC lideri + koordinatörler, bazen AGC'nin tüm üyeleri." Yani kimin yöneteceği ekip başına, panelden bir ayarla seçilir. Aynı gün ayarın ayrıntısındaki yedi soru (A1–A7) önerildiği gibi kabul edildi.

**Yusuf, 2026-10-25** (admin paneli incelemesi): ekip üyeleri etkinliklerin yarışmacılarını ekleyip düzenleyebilir, ama bunu ekibin lideri seçer. Bu ayar ADR-0065'in 2026-10-25 ekinde yazıldı ve core'da uygulandı.

Bugün geçerli olan:

1. **Organizatör.** Yarışmayı açmak, düzenlemek, durumunu değiştirmek, yarışmacı (Entrant) eklemek, puan yazmak, sonucu ilan etmek ve arşivlemek Event'in Owner team'inin Leader'larının (ADR-0065'le üst ekiplerinkiler de), `competition:manage` rolünün ve Privileged'ın işidir. Owner team'i olmayan Event'te yalnız Privileged yönetir (ADR-0018). Ekip üyeliği tek başına yarışmayı yönetmez; ekip "Tüm üyeler" ayarını açarsa üyeler de yönetir (aşağıda, 2026-10-31). Bu, "Açık"taki önerinin ve 2026-10-12 kararındaki varsayılanın ("liderler ve koordinatörler") aynısıdır.
2. **İlk ekip ayarı: `members_manage_competitors`.** *(2026-11-23'te kalktı; aşağıdaki "Ek: üye yalnız kendini yarışmacı ekler" geçerlidir. Bu madde tarihçe olarak duruyor.)* Ekibin kendi grubunun özniteliğidir.
   - Ekibin üyelerinin, ekibin etkinliklerinde eski yarışmacı kaydını (Competitor) ekleyip düzenleyip silip silemeyeceğini söyler.
   - Varsayılan açıktır, yani ayardan önceki kural: üyeler yazar. `false` olunca yazma yalnız ekibin Leader'larında, üst ekiplerin Leader'larında ve Privileged'dadır.
   - Okuma ve kişinin kendini yarışmacı olarak kaydetmesi ayardan etkilenmez.
   - Ayar yalnız daraltır. Bu yüzden ekibi yöneten (ekibin ya da üst ekibin Leader'ı) yazar; korunan grupta yalnız Privileged. Ekip yetki devri kapalıyken yalnız Privileged yazar.
   - Yalnız bir ekibin kendi grubu ayar taşır; Leader grubu, alan ve kök taşımaz. Alt ekibe miras yoktur: karar Owner team'in kendi grubundan okunur.
   - Değer okunamazsa ya da ekip kodu tek bir grubu göstermiyorsa varsayılan geçerlidir.
   - Her değişiklik ekip denetim kaydına eski ve yeni değerle yazılır (ekip grubunun öznitelik değişikliği olarak); reddedilen yazma da yazılır.
3. **ADR-0065 karar 8 ile ilişki.** `members_manage_competitors`, Privileged'da kalan öznitelikler (`public_listing`, `public_leaders`, `team_door_scan`) arasında değildir; onlar yetkiyi genişletir, bu yalnız daraltır (ADR-0065'in 2026-10-25 eki).
4. **2026-10-12'de kabul edilen, henüz uygulanmamış kurallar:**
   - **Kimse kendi yarışmacısına puan yazamaz** (A3): Leader ve Privileged dahil. Bugün yalnız Judge için yazılıydı. *(2026-10-31: core #336 ile uygulanıyor, yayında değil.)*
   - **Yarışma görevlisi** (Competition staff) isteğe bağlıdır ve tek bir yarışma kapsamlıdır. Görevli yarışmayı organizatör gibi yönetir ve sonucu ilan eder (A5); yeni yarışma açamaz, görevli atayamaz, arşivleyemez, seri ayarını değiştiremez.
   - **Seri ayarı** (dönem tarihleri, toplama kuralı, hazır puanlar) yalnız Leader'da ve üstündedir (A2).
   - **Kulüp genelinde kilit yok** (A7): ayar ekip ekip değişir.
   - Ayar yalnız yarışmaları kapsar, etkinlik açmayı kapsamaz (A6).

### Kapandı: "Tüm üyeler" ayarını lider açar (Yusuf, 2026-10-31)

Bu ekin "Açık" sorusu ("Tüm üyeler yarışmayı yönetsin" ayarını lider kendisi açabilir mi?) kapandı: **evet, lider açar.** 2026-10-12 kararıyla aynıdır. ADR-0065'e bu ayar için istisna eki yazıldı (2026-10-31).

- **Ayar:** ekibin kendi grubunun özniteliği `team_competition_manage`. Panelde "Yarışmaları kim yönetir": *Liderler ve koordinatörler* (varsayılan) ya da *Tüm üyeler*. Yazan, yarışmacı ayarıyla aynıdır: ekibi yöneten ve Privileged; korunan grupta yalnız Privileged.
- **Açıkken üyeler:** Owner team'in üyeleri, alt ekiplerinin üyeleri dahil (A4), yarışmayı açar, düzenler, durumunu değiştirir, yarışmacı ekler, puan yazar ve geri alır. Sonuç ilanı geldiğinde onu da yapar (A1). Arşivleyemez, geri getiremez, görevli atayamaz, seri ayarını değiştiremez (A2). Üst ekibin sıradan üyesi ve kardeş ekip yine yönetmez. Owner team'i olmayan Event'te ayar okunmaz.
- **Okunamazsa kapalı.** Değer yoksa, okunamazsa ya da ekip kodu tek bir grubu göstermiyorsa ayar kapalıdır. Leader'ın yetkisi bundan etkilenmez.
- **Defter dayanağı.** Her puan satırı yazanın ve geri alanın dayanağını tutar: `privileged`, `leader`, `member_setting` (ileride `staff`). Ayar kapatılınca üyelerin yetkisi biter; yazdıkları satırlar kalır ve hangi yetkiyle yazıldıklarını söyler.
- **Kimse kendi yarışmacısına puan yazmaz** (A3, yukarıda 4. maddede): yazan ya da geri alan kişi o Entrant'ın bilet sahibiyse istek reddedilir. Leader ve Privileged dahil.
- **Aday listesi.** Üyelerin Ticket okuma yetkisi yok. "Gelenlerden ekle" için core yarışma yetkisiyle açılan dar bir liste verir: bilet, ad, misafir mi, check-in var mı, zaten yarışmacı mı. E-posta, telefon ve form cevabı yoktur.
- Uygulama: core #336 (yayında değil). Panel anahtarı ayrı iş (core-frontend).
- *Not (2026-11-23'te değişti):* `members_manage_competitors` kalktı; Entrant eklemeyi de kapsamaz. Başkasını yarışmacı (Competitor ya da Entrant) yalnız yarışmaları yönetebilenler ekler; bu ayarın "Tüm üyeler" seçeneği açıksa ekibin üyeleri de. Sıradan üye yalnız kendini ekler ve çıkarır (aşağıdaki ek).

### Endüstri uygulamasıyla karşılaştırma

**Uyanlar:**
- **Microsoft Teams üye izinleri.** Ekip sahibi, sahip olmayan üyelerin neyi yapabileceğini ekip başına açıp kapatır; ayarı üye değiştiremez. Teams'te üyelerin kanal açması gibi izinler varsayılan açıktır; `members_manage_competitors` da varsayılan açıktı (2026-11-23'te kalktı).
- **Teams "Who can manage tags".** İki seçenekli tek bir seçim (*Team owners* / *Team owners and members*) ve onu ekip sahibi değiştirir. "Yarışmaları kim yönetir" de böyledir (2026-10-31).
- **Entra'da kapsamlı rol ataması.** Yetki bütün kiracıya değil, bir birime ya da tek bir kaynağa verilir. Bizde ekip ağacı (ADR-0065) ve yarışma başına görevli.
- **Entra denetim kaydı.** Aktör, hedef, eski ve yeni değer (ADR-0065 karar 9).

**Sapmalar (hepsi):**
1. **Ayarı üst ekip de değiştirir.** Teams'te ayarı yalnız o ekibin sahipleri ve kiracı yöneticisi değiştirir. Bizde ADR-0065'in kalıtımı gereği üst ekibin Leader'ı da değiştirir.
2. **Kulüp genelinde kilit yok** (A7). Teams'te kiracı yöneticisi bazı seçimleri ekip sahiplerinden alabiliyor ("Team owners can change who can manage tags").
3. **"Üye" alt ekiplerin üyelerini de kapsar.** Microsoft 365 gruplarında iç içe üyelik yok; bizde Member tanımı alt ağacı içerir (A4; GitHub'ın iç içe takımları gibi).
4. **Tek anahtar.** Teams'te birçok üye izni anahtarı var; bizde 2026-11-23'ten beri yalnız yarışma yönetimi (yarışmacı anahtarı kalktı).
5. **Kendi puanını yazma yasağı herkese** (A3). Teams'te karşılığı yok.
6. **"Tüm üyeler" varsayılan kapalı.** Teams'te üyelerin kanal açması gibi izinler varsayılan açıktır; yarışma yönetimi yarışmacıların adlarını ve puanlarını kapsadığı için bizde varsayılan *Liderler ve koordinatörler*.

### Kaynaklar

- Microsoft Teams, etiketleri yönetme ("Who can manage tags"): https://learn.microsoft.com/en-US/microsoftteams/manage-tags
- Microsoft Learn, Teams'te kanallara erişimi yönetme: https://learn.microsoft.com/en-us/training/modules/manage-collaboration-experiences-for-chat-channels/07-manage-access-channels
- Microsoft Entra, rolleri farklı kapsamlarda atama: https://learn.microsoft.com/en-us/entra/identity/role-based-access-control/assign-roles-different-scopes

## Ek: üye yalnız kendini yarışmacı ekler; `members_manage_competitors` kalktı (2026-11-23)

**Yusuf, 2026-11-23:** "Üyelerin yarışmacı ekleyebilmesi çok saçma ve bir açık; Ahmet Kaya olsam Yusuf İnan diye birini ekleyebilirim. Yöneticiler, etkinlik sahipleri vs ekleyebilmeli veya kişi kendisi katılabilmeli."

Yukarıdaki ekin 2. maddesi (`members_manage_competitors`, varsayılan açık) ve Entrant notu bu kararla değişti:

- **Ayar kalktı.** core `members_manage_competitors`'ı okumaz; ayar ucu onu almaz. Gruplarda eski değer kalabilir; okunmadığı için etkisizdir.
- **Başkasını yarışmacı ekleyen, düzenleyen, silen yalnız yarışmaları yönetebilenlerdir:** Privileged (yarışmacı yönetme rolü), Owner team'in Leader'ları (koordinatörler dahil) ve üst ekiplerin Leader'ları, etkinliği düzenleyebilen üyeler (etkinlik politikası; *aynı gün kalktı, aşağıdaki ek*) ve "Yarışmaları kim yönetir" *Tüm üyeler* iken ekibin üyeleri. Eski kayıt (Competitor) ve yarışma modülü (Entrant) aynı kurala bağlıdır.
- **Sıradan üye yalnız kendini ekler ve çıkarır,** kendi kullanıcı kimliğiyle; kendine puan ya da kazanan veremez. Ekip dışından giriş yapmış kişi de kendini ekleyebilir. Okuma değişmez.
- Kalan tek ekip ayarı "Yarışmaları kim yönetir"dır (2026-10-31 eki). Bu ekteki karşılaştırmanın "İki anahtar" sapması tek anahtara iner.
- Uygulama: core-backend #387, core-frontend #138 (panelde anahtar kalktı).

## Ek: etkinliği düzenlemek başkasını yarışmacı eklemeye yetmez (2026-11-23, ikinci)

Yukarıdaki ekteki listeden "etkinliği düzenleyebilen üyeler (etkinlik politikası)" çıktı. Etkinlik politikası (örneğin GECEKODU'da üyelerin etkinliği düzenleyebilmesi) yarışmacı yazmasında artık okunmaz; eski kayıt (Competitor) da yarışma modülü (Entrant) gibi yalnız yarışmaları yönetebilenlere bağlıdır.

- **Başkasını yarışmacı ekleyen, düzenleyen, silen:** Owner team'in Leader'ları (koordinatörler dahil), üst ekiplerin Leader'ları, "Yarışmaları kim yönetir" *Tüm üyeler* iken ekibin üyeleri ve Privileged (YK, ADMIN; `competitor:manage` ya da `competition:manage`).
- **Kişi kendini ekler ve çıkarır;** kendine puan ya da kazanan veremez. Okuma değişmez.
- Etkinlik politikası etkinliği düzenleme, bilet okuma ve sertifika kararlarında aynen geçerlidir; yalnız yarışmacı yazmasından düştü.
- Uygulama: core-backend #393 (59ac199).

## Ek: birden çok aşama, geçiş ve birleşik sonuç (2026-12-25)

Bir Competition'ın en çok on Stage'i olur; Stage'ler arka arkaya gelir ve tarihleri çakışmaz. Tek Stage'li yarışmanın kuralları ve API yanıtları değişmez.

- **Geçiş (Advancement) bir defter satırıdır.** Organizatör bir Stage'den sonrakine geçenleri ilk N, puan sınırı ya da elle seçimle belirler ve nedenini yazar. Geçenler o anda kaydedilir: önceki Stage'de sonradan düzeltilen puan onları kendiliğinden değiştirmez, panel geçişin eskidiğini gösterir. Geçiş düzenlenmez, nedeniyle geri alınır.
- **İlk N'de son sırayı paylaşanların hepsi geçer.** Sayı tam tutsun isteniyorsa eşitlik önce bozulur.
- **Geçmeyen Entrant sonraki Stage'in hiçbir tablosunda yoktur** ve orada puan alamaz. Önceki Stage'in sıralamasında kalır.
- **Organizatör dışındakiler tek tablo görür:** birinin geçtiği son Stage'inki, o Stage'in kendi görünürlüğüyle. Önceki Stage'lerin tabloları organizatörde kalır.
- **Sonuç Stage'in değil, yarışmanındır.** Result publication son Stage'dekileri sıralar. Puan üç yoldan biriyle çıkar: son Stage'in puanı (varsayılan), Stage puanlarının ağırlıklı toplamı ya da her Stage'deki dereceye verilen puan.
- **Farklı stratejilerin puanı olduğu gibi toplanmaz.** Ağırlıklı toplamda puanlar önce Stage'in en yükseğine ya da en düşük ve en yüksek arasına oranlanır; oranlamadan toplamak yalnız bütün Stage'ler aynı stratejideyse seçilir.
- **Eşit toplamda son Stage'deki derece ayırır;** o da eşitse derece paylaşılır.
- **İlan edilmiş sonuç değişmez.** Geçiş, geri alma, yeni Stage ya da başka bir birleştirme kuralı yalnız bir sonraki sürüme girer.

## Ek: takımı yarışmacılar da kurar (2026-12-29)

Takım alan bir Competition'da takımı organizatörün yanında yarışmacıların kendisi de kurabilir. Organizatör, kimin kurduğuna bakmadan her takımı değiştirir. core'da bir ayarla açılır ve kapalı doğar.

- **Yalnız kayıt açıkken** (`open`) ve yalnız Event'te kendi adına etkin Ticket'ı olan kişi. Yarışma başlayınca takımı yalnız organizatör değiştirir. Hesabı olmayan misafiri takıma organizatör ekler.
- **Kaptan seçilmez, türer:** yarışmacıların kurduğu takımda en uzun süredir bulunan hesaplı üyedir. Ayrılırsa ya da hesabı silinirse sıradaki üye olur. Organizatörün kurduğu takımın kaptanı yoktur ve üyesi kendiliğinden ayrılmaz.
- **Takıma davet koduyla katılınır.** Kod rastgeledir, süresi vardır, takım başına tektir; kaptan üretir, yeniler ve geri alır. Biri takımdan ayrılınca ya da çıkarılınca düşer. core yalnız özetini tutar. İşe yaramayan her kod aynı yanıtı alır, deneme kişi başına sınırlıdır.
- **Üye sayısının en çoğu katılmayı durdurur.** Organizatör için eskisi gibi yalnız uyarıdır.
- **Puanı olan takıma kodla girilmez,** Judge kendi yarışmasında takım kuramaz ve katılamaz.
- **Son üye ayrılınca takım çekilmiş olur;** Entrant silinmez.
- **Yarışmacının kendi takımıyla ilgili yaptığı, yarışmayı yürütmek sayılmaz.** Geçmişte kendi dayanağıyla (`entrant`) durur; organizatörün kendine ödül vermesi uyarısı bu satırlara bakmaz.
- **Yarışmayı düzenleme yetkisi de olan yarışmacı bunun dışındadır.** Takım açması ve katılması kendi yetkisinin dayanağıyla yazılır, uyarı onu sayar. Takımından kendisi ayrılamaz, onu başka bir organizatör çıkarır: ayrılsaydı, yarışırken göremediği başkalarının teslimini okuyabilirdi. Yetki takıma girdikten sonra verilse de kural aynıdır.
- **Yalnız okuyabilen de ayrılamaz.** Yarışmayı değiştiremeyen ama organizatörün gördüğünü okuyabilen yarışmacı (DK) takımından kendisi çıkamaz. Yarışmayı yürütmediği için takımını yarışmacı dayanağıyla (`entrant`) değiştirir, uyarı onu saymaz.
- **Yetkiyi token söylemiyorsa Keycloak söyler.** Token'da düzenleme yetkisi görünmeyen kişinin yetkisi takım açarken, katılırken ve ayrılırken Keycloak'tan okunur: token grup taşımıyor ya da yetkiden eski olabilir. Okunamazsa istek reddedilir (`503`), kimse yetkisiz sayılmaz.

**Karşılaştırma.** CTFd'de de davet kodunu yalnız kaptan üretir, kod sürelidir ve takımın üye sınırı katılmayı durdurur. Sapmalar: kodun süresi bir gün değil yedi gündür ve geri alınabilir; kaptan takımı kuran kişi olarak saklanmaz, üyelikten türer; takımın adını kaptan değil organizatör değiştirir.

## Ek: veri yarışması tahmin dosyasıyla puanlanır (2026-12-29)

`metric` stratejisinde Entrant bir tahmin dosyası gönderir, core dosyayı organizatörün cevap anahtarıyla karşılaştırıp puanlar. Yarışmacının yazdığı hiçbir şey çalıştırılmaz. core'da bir ayarla açılır ve kapalı doğar.

- **Bir dosyadan iki puan çıkar.** Herkese açık puan satırların bir bölümünden hesaplanır (varsayılan %30) ve yarışma sürerken tabloyu sıralar. Gizli puan kalan satırlarındır ve sonucu belirler. Satırları core rastgele böler; kimse seçemez ve hiçbir yanıt hangileri olduğunu söylemez. Hata ölçülerinde yarışmacı, puandan hangi satırların herkese açık olduğunu çıkarabilir; bu, gizli satırların cevapları hakkında bir şey vermez.
- **Gizli puanı ilk sonuç ilanına kadar yalnız organizatör görür.** Kendi de yarışan organizatör göremez. İlandan sonra Entrant kendininkileri görür.
- **Cevap anahtarı hiç kimseye geri dönmez,** yükleyene de. Puanlanmış ya da sırada bekleyen bir tahmin varken anahtar, ölçü ve satırların bölünmesi değişmez. Yalnız puanlanamamış tahminler varsa değişir: yanlış anahtar gelen dosyaları düşürür, düzeltilebilmelidir.
- **Günlük gönderim sınırı Entrant'ındır** (varsayılan 5): takım birlikte kullanır, gün Türkiye saatiyledir. Okunamayan dosya haktan düşmez. Dosyaların durduğu özel depoya ulaşılamazsa tahmin düşmez, sırada bekler.
- **Sonuç için Entrant tahmin seçer** (varsayılan 2). Seçmediği kadarını en iyi herkese açık puanlıları doldurur. Eşit puanda varsayılan olarak erken gönderen öndedir; yarışma dereceyi paylaştırabilir.
- **Dosya etkinlikten 90 gün sonra silinir,** puan kalır. Cevap anahtarı aşamayla birlikte durur; kopyalanan yarışmaya geçmez.
- **Ölçüler:** `accuracy`, `f1_macro`, `rmse`, `mae`. Hata ölçüsünün puanı eksi yazılır, çünkü her tabloda yüksek puan öndedir. En iyisi 0 olduğu için birden çok aşamalı ağırlıklı toplamda yalnız en düşük ve en yükseğin arasına oranlanır; başka türlü, hiç göndermeyen gönderenin önüne geçerdi.

**Karşılaştırma.** Model Kaggle'ındır: iki tablo, takımın ortak günlük sınırı, sonuç için seçilen gönderimler. Kaggle'ın yarışmaya bıraktığı sayılar ile eşitlikte erken gönderenin önde olması bizim varsayılanımızdır, değiştirilebilir. Sapma: Kaggle hatayı küçükten büyüğe sıralar, biz eksi puanla büyükten küçüğe.

## Ek: küçük CTF bayrakla puanlanır (2026-12-29)

`ctf` stratejisinde Stage'in Item'ları birer görevdir. Entrant görevde bulduğu bayrağı yazar, core doğru olup olmadığını hemen söyler. Görevin metni, dosyaları ve sunucusu core'da değildir. core'da bir ayarla açılır, kapalı doğar ve bayrak anahtarı yoksa açılmaz.

- **Bayrak hiçbir yerde düz metin durmaz.** Sabit bayrağın anahtarlı özeti, düzenli ifadenin şifrelisi saklanır. Büyük küçük harfe bakmayan bayrakta iki tür de aynı kuralı kullanır: I ile i aynı harftir, İ ile ı yalnız kendisidir. Bayrak yazana da geri dönmez; yanlış denenen metin de saklanmaz. Anahtar değişirse bayraklar yeniden yazılır, çözülmüş görev çözülmüş kalır.
- **Doğru bayrak defterde kabul edilmiş bir karardır,** ipucunun bedeli bir düzeltmedir. Organizatör ikisini de öteki satırlar gibi nedeniyle geri alır.
- **Görevin değeri sabittir ya da çözüldükçe düşer;** düşüş önce çözenlere de işler. Çekilen, diskalifiye olan ya da çözümü geri alınan Entrant sayılmaz. İlk çözene ek puan verilebilir. Eşit puanda son çözümü erken olan öndedir.
- **Takım birlikte çözer:** tek çözüm, ortak yanlış sayısı, ipucuna tek bedel. Puan ipucunun bedelinden azsa ipucu açılmaz; birinin açtığı ipucu değişmez. Arşivlenen görevin çözümü gibi ipucunun bedeli de sayılmaz, görev geri gelirse ikisi de sayılır.
- **Deneme yalnız yarışma sürerken, Stage'in tarihleri arasında** ve sınırlıdır: dakikada yanlış sayısı (varsayılan 10) ve istenirse görev başına toplam. Görevler Stage başlamadan görünmez.
- **Değeri düşen görevin puanı tabloyu ele vermez:** tablo Entrant'a kapalıyken (genel sayfaların kapalı, etkinliğin yayında olmaması dahil) görünmez, donmuşken donduğu andaki değerdir.
- **Kendi de yarışan organizatör** ilk sonuç ilanına kadar ve yarışma yeniden açılıp sürerken ipuçlarını ve denemeleri okuyamaz; bayrak ve ipucu hiçbir zaman yazamaz.
- **Denemeyi takımdan kimin yaptığı tutulmaz.** Denemeler etkinlikten 90 gün sonra silinir; yanlış sayısı ve çözümler kalır. Bayrak ve ipucu kopyalanan yarışmaya geçmez.

**Karşılaştırma.** Değer formülleri CTFd'nin kodundakidir. Sapmalar: bayraklar ve denemeler düz metin saklanmaz; değerler tam sayıyla hesaplanır, CTFd'nin kayan noktası çok seyrek bir puan fazla verir; ilk çözen ek puanı bizimdir; eşitlikte ipucu açma anına bakılmaz.
