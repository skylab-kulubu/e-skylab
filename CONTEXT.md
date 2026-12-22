# SKY LAB Platform

Yıldız Teknik Üniversitesi SKY LAB kulübünün etkinlik, üyelik, kimlik ve yayın platformu. Kimlikte kaynak Keycloak; her uygulama kendi verisini tutar. Servis ve depo sahipliği için [`docs/repositories.md`](docs/repositories.md), sistem sınırları için [`docs/architecture.md`](docs/architecture.md), kararlar için [`docs/adr/`](docs/adr/README.md) kanoniktir. Bu sözlük değişiklikleri PR ile gelir.

**Deletion lifecycle**:
A user-facing durable domain record is Archived, Revoked, Disabled, or Anonymized rather than physically deleted. Normal reads hide it; authorized management views may include and restore it when the domain permits restoration. `DELETE` may remain the HTTP verb but means an idempotent lifecycle transition. Secrets and ephemeral infrastructure data (sessions, handoff/reset tokens, caches, expired drafts and queue residue), removable relationship rows, and PII erased by Account erasure are hard-deleted; keeping those as “soft-deleted” data is forbidden. Database `ON DELETE CASCADE` may clean children inside an aggregate only on maintenance purge, never erase independent history through a public delete operation.
_Avoid_: one generic `deleted` boolean for every domain; physically deleting Events, Tickets, Check-ins, Certificates, Forms, published CMS content, mail history, or templates from an operator action; retaining account PII behind `deleted_at`; exposing archived rows in normal/public reads; migrating inactive legacy repositories

## Language

**User**:
A person who can sign in through Keycloak. The core app keeps a local shadow of that person (same id as Keycloak `sub`) for domain foreign keys and club-profile fields: schoolEmail, skyNumber, avatar, LinkedIn, university, faculty, department, phone, and the bound Student-card UID (unique on this table; not a Keycloak attribute). The directory of members is Keycloak, not this table. `schoolEmail` comes from the JWT `school_email` claim on JIT; empty claims do not wipe a stored value. User search (`GET /v1/users?q=`) is against this shadow (email, schoolEmail, name), not Keycloak. Club profile on this shadow is not an Event Apply extra. Privileged people (or whoever already may manage that User in admin) may PATCH name, LinkedIn, university, faculty, department (not for a YTÜ-linked User), and phone; skyNumber and password stay off that write. The person's Keycloak account (sign-in on or off, e-mail and its verification, a temporary password shown once, the password reset mail, required actions, credentials, linked providers, the brute-force lock) is managed from the person card through core: `users:manage` writes, only ADMIN changes a Privileged person's account, nobody changes their own there, and every change is a Team audit record row (ADR-0083).
_Avoid_: LDAP user, account, ldapUser; storing a Mifare UID in Keycloak; treating the operator JWT `UserDto` as another person's card; treating university/faculty/department as only an Apply extra; managing a person's account in the Keycloak console instead of the person card; changing one's own account from the person card; impersonating a person

**User phone**:
The phone number on the User shadow. Written only by admins (the Privileged user card and admin PATCH) until phone verification exists; the person may see their own number read-only in Account center, so `GET /v1/users/me` returns the caller's own phone. Not the public team roster, not SkyPass, not CMS, not guest-facing Ticket UI as "User phone", not forms.
_Avoid_: returning another person's phone on any non-admin payload; treating JWT `phoneNumber` as another person's card; treating guest Ticket phone as this field; self-editing phone before verification exists

**Member**:
A User in the `UYELER` tree. There is no second flag or LDAP status; membership *is* that group.
_Avoid_: LDAP user, federated user, ldapUser, member flag

**Account Console**:
Keycloak's self-service UI on `e.yildizskylab.com` (`/realms/{realm}/account`) for password, sessions, passkeys, and IdP profile. It remains the IdP console; sky-app does not open it today and must not grow a Custom Tabs path to it as a stopgap. Superadmin is club admin, not this panel.
_Avoid_: stuffing password/sessions into superadmin; treating waffle or the club switcher as the account UI; treating Custom Tabs to `e.` as the sky-app account product; writing a second IdP or user-store

**Account center**:
The standalone Next.js account product at `https://my.yildizskylab.com` where a User manages everything about their own account: name (unless a Verified YTÜ account), username, Personal e-mail and Primary e-mail (the Club e-mail is shown read-only), password, passkeys, TOTP, sessions and devices, club profile and profile picture, a read-only Permissions view, own phone read-only, and deleting the account. Reached from club consoles and in-product from sky-app so it does not feel like a website. `my.` owns the product UI, the BFF session and every self-service action; credential and e-mail mutations run through the sky-account SPI after Sudo mode, never through a hop to `e.`. `e.` is visible only for the initial login (including Self-registration and the Login code), the YTÜ Microsoft link, and the Microsoft fallback of Sudo mode for a YTÜ-linked person who has no password, passkey or TOTP. Self-delete is requested here and blocks access immediately; the Account erasure that follows is run by core, and Account center only shows its progress. There is no "applications you use" screen. Not Place, not superadmin.
_Avoid_: sending the person to `e.` for password, passkey, TOTP or e-mail changes; treating Keycloak Account Console as a destination; stuffing account management into superadmin or the club switcher; making a Keycloak theme the product; handing sky-app account management to the system browser (Custom Tabs / Safari); `account.yildizskylab.com` as the hostname; hard-deleting the core User through the cascade-prone admin delete path; managing other people's accounts here; Account center orchestrating the erasure in other services

**Account erasure**:
What follows a confirmed deletion request. Access is already blocked everywhere; core's deletion worker then has every service that holds the person's data erase it (one Erasure command, ADR-0106: a single event every service answers), anonymizes core, and deletes the Keycloak identity last, only after every service has confirmed. Records the club keeps stay without the person's data: actors become Silinmiş kullanıcı, and mail bodies and free text naming the person are deleted. Issued Certificates keep the recipient name and published News keeps its author byline. It must finish within 30 days, and proof that it finished, without the e-mail, is kept at least three years. See ADR-0051.
_Avoid_: Account center or an outbox consumer as the orchestrator; deleting the Keycloak identity before every service confirms; treating a disabled or closed account as erased; partial masking as erasure; keeping a hash of the e-mail to prove the erasure

**Erasure command**:
Core's request to every service that holds a person's data to erase it for one deletion request. Since ADR-0106 it travels on RabbitMQ: when the request reaches the service steps, core publishes `core.account.erasure_requested` from its outbox on `core.events`, naming only the request and the person (`request_id`, `sub`). A service that keys data by e-mail reads the person's addresses (Primary, School and Personal e-mail; never the Club e-mail, which belongs to the Club mailbox) from core by claim check while its step is open; they are never in the message, the outbox, a queue, logs or storage. Each service answers with its own `<service>.account.erasure_completed` event and core waits for every answer (a saga). Repeating it is safe: a service with a receipt answers a repeat from its first result, one without redoes the work and finds nothing left. The service decides, within the Deletion lifecycle rules, what it deletes and what it keeps under Silinmiş kullanıcı.
_Avoid_: an HTTP call to the service (only during ADR-0106's switch-over, and for Forms until its owner ships a consumer); addresses in the message; a service pulling deletions from core on its own; a service erasing on `core.account.erasure_started` (that event only blocks the person); storing the addresses to retry later

**Silinmiş kullanıcı**:
The one shared stand-in that replaces an erased person wherever a service keeps a record that must name an actor (who sent, approved, edited, archived). Everyone erased becomes the same placeholder, so it links nothing and cannot be signed in as.
_Avoid_: a per-person pseudonym; keeping the former name or e-mail beside it; treating it as a User; ghost user

**Retention period**:
How long one category of personal data is kept, set by its purpose (ADR-0062). It runs from an anchor: the end of the Event, the close of the form, the send, or the record time. When it ends, the data is erased or anonymized. The record stays and the person goes, as in the Deletion lifecycle. "Indefinite" is allowed only while the purpose lasts (the account is open, the consent stands, the certificate is verified, the result is published) or once the data is anonymous. Archiving a record does not stop its clock.
_Avoid_: keeping data "just in case"; an indefinite period with no purpose behind it; treating archived as expired or expired as archived; one period for a whole table when its columns serve different purposes (an IP and the click it belongs to)

**Contact consent** (Davet onayı):
A person's explicit, optional consent to receive mails about SKY LAB's other events and announcements (text `davet-v2`, "Diğer etkinlik ve duyurulardan haberdar olmak istiyorum"; before 2026-10-24 only future event invitations, `davet-v1`; ADR-0062 addendum 2026-10-24). It is the only basis for mailing someone who is not a Member about anything but the event they signed up for: a guest, a player, or a rejected applicant. Mails about the event they signed up for (ticket, change, cancellation, feedback form, certificate) need no consent. Given without login, it counts only after the person confirms it by mail. Core keeps the single record in `contact_consents`: e-mail, purpose, channel, text version, source, given, withdrawn, end reason, last event. Guest apply, Forms, Place and Guessr write to it, and SkyNotify reads its invitation list only from it; SkyNotify applies it to a non-Member, with or without an account, in the Form respondents audience (ADR-0087; today SkyNotify's gate covers only addresses without an account, the rest is SkyNotify work). The box is unticked, separate from the privacy notice, and never a condition of the service. Every invitation carries a signed opt-out link, and withdrawing can be repeated with the same result. Three years without attendance triggers one renewal question. Account erasure deletes it. Member and alumni announcements are not Contact consent; they go out without it and carry an opt-out. A team Invitation is not one of its invitations either: it is the inviter's one-off transactional mail (ADR-0084).
_Avoid_: a pre-ticked box; folding it into the privacy notice or the terms; staff ticking it for someone else; asking past guests for consent by mailing them; each app keeping its own consent list; promotional content (a discount code, a company job ad, a sale, a raffle) in an invitation to someone without the promotional consent, while a short sponsor thank-you or logo in an informative invitation is fine (ADR-0062 addendum 2026-10-24); a suppression list after erasure

**Promotional consent** (Tanıtım izni):
A person's single, explicit, optional consent to receive mails whose main purpose is promotion: a discount code, a company job ad, a sale, a raffle (ADR-0062 addendum 2026-10-24). One per person, kept in core's `contact_consents` with purpose `promotional`; no renewal question. The unticked toggle shows only in the communication preferences in the Account Center, so only a person with an account gives it; there is no box on the first Account Center screen after sign-up or in SkyForms forms, because the club sends no promotional content today (ADR-0062 second addendum 2026-10-24). It is withdrawn in the communication preferences, by the unsubscribe link in a promotional mail, or by writing to info@. The proof is kept 3 years after withdrawal; account erasure deletes it. A short sponsor thank-you or logo in an informative announcement is not promotion and needs no promotional consent.
_Avoid_: a pre-ticked box; one consent per team or category; treating a short sponsor thank-you as promotion; hiding the toggle in the communication preferences; a promotional box in forms or on the first screen after sign-up; folding it into Contact consent or the Announcement preference

**Club archive**:
What the club keeps indefinitely as its history: published winners, speakers and event photos, issued Certificates (name, Event, serial), announcements without recipients, a Member's attendance and contest history while the account exists, and anonymous counts. A guest's history joins it only after the guest identity is cleared. It is published with notice at registration and at the venue, and a person may ask to be removed. Groups smaller than ten are merged in statistics, so that they cannot point to a person.
_Avoid_: treating the archive as a reason to keep contact data, IPs or mail bodies; keeping unpublished results as "archive"; refusing a removal request because the item is archived

**Periodic destruction run**:
One daily execution of a service's retention job. It erases or anonymizes whatever passed its Retention period that day and writes a person-free receipt (rule, time, row count) that is kept at least three years. Each service runs its own job over its own data. The 90-day `PERIODIC_DESTRUCTION_INTERVAL` is the reporting and alarm unit, not the run frequency: each period ends with a destruction report, and a period with no successful run raises an alarm. Modes are `off`, `dry-run` and `apply`, and every service starts in dry-run. After a backup restore it runs once in apply mode.
_Avoid_: a 90-day batch as the only run; an in-process timer that restarts with every release; core writing into another service's database; receipts that name a person, an e-mail or a row id; switching straight to apply without a dry-run

**Sudo mode**:
A fresh re-verification inside Account center that a sensitive action (password, passkey, TOTP, e-mail, delete) requires: the person proves it is them with their password, a passkey or a TOTP code, and the proof is good for five minutes. A person who has none of these proves it with a six-digit code mailed to their current Primary e-mail (the Login code's rules, bound to that Account center session, sent by the sky-account SPI); a Verified YTÜ account is also offered re-authentication with Microsoft. See ADR-0063.
_Avoid_: a Keycloak `prompt=login` hop as the default step-up; treating the login `auth_time` as sudo; skipping sudo because the session is fresh; offering the e-mail code to someone who has a password, passkey or TOTP; sending it to any address but the current Primary e-mail

**sky-account SPI**:
The SKY LAB Keycloak extension that performs every self-service identity mutation for Account center: credentials and e-mail after Sudo mode, plus name and username changes (the realm keeps names, e-mail and username read-only for the person elsewhere, so this extension is the single place the Verified YTÜ lock, uniqueness and cooldown rules are enforced). Keycloak remains the identity store; the extension is deployed inside the Keycloak image like the other SKY LAB providers.
_Avoid_: a Keycloak fork; Keycloak Admin REST through a service account; Application Initiated Actions as the product path for credential, e-mail, name or username changes; calling it from any client other than Account center. Not covered by that rule: the YTÜ Microsoft link, which Account center starts with `kc_action=idp_link` because only a login at Microsoft can prove it, and the offers the sign-in flow on `e.` makes right after Self-registration (YTÜ link, passkey, password), which are part of sign-in and may use Keycloak's built-in actions (ADR-0063). Not covered by that rule either: the Club e-mail, which SkyMail writes through the separate `sky-club-email` provider with its own guard (ADR-0100 addendum 2026-12-03)

**Web handoff**:
How SkyApp opens a SKY LAB website inside its WebView already signed in: the app asks Keycloak (the `sky-handoff` SPI provider, not Account center) for a 45-second single-use code for a Handoff target and a path, the WebView opens it with the per-code proof header, and Keycloak sets up the browser session and sends the person to the target's own sign-in entry, which completes silently. The browser session keeps the app's original `auth_time`, so actions that need a fresh login still ask for one. See ADR-0048.
_Avoid_: routing it through `my.`; putting the target URL, the proof or a token in logs; asking for credentials inside the WebView; treating the handoff as a fresh login; calling it "native handoff" (the retired Account center version)

**Handoff target**:
A Keycloak client that a Web handoff may land on, named by its `client_id` (first `account-center` and `skyforms`) and enabled by attributes on that client: on/off, sign-in entry path, return parameter name. Only members of the `/ADMIN` group change them, through superadmin (the SPI accepts only the superadmin client's token); the origin is always `https://*.yildizskylab.com`.
_Avoid_: a free-form URL allowlist; storing the list in env vars; giving core or superadmin `manage-clients`

**Panel module** (Panel modülü):
A product's admin-only screens, built in the product's own repository and loaded into the admin panel at runtime ([ADR-0108](docs/adr/0108-the-admin-panel-is-a-shell-that-loads-product-admin-modules-at-runtime-with-module-federation.md)): the product's section of the sidebar and the pages under the one path prefix the panel gives it. The panel is the shell: sign-in, session, BFF, top bar, sidebar frame, club and console switcher, core's own screens. The panel hands the module React, skylcn-ui and the contract package; the module bundles none of them. Core lists the modules a person may see in `GET /v1/users/me/shell`; the product's API still checks every action. A product that members use is a separate app, not a Panel module.
_Avoid_: writing a product's admin screens into `core-frontend`; a module that brings its own React; loading a module from another origin or one built outside the club's repositories; treating a hidden module as a closed one; micro frontend as the domain term

**Verified YTÜ account**:
A User whose Keycloak identity has a federated link to the YTÜ Microsoft identity provider (alias `OBS`). Its name and School e-mail are locked; an unverified account (for example one opened by Self-registration) may link YTÜ later, from Account center or right after Self-registration, and becomes locked then.
_Avoid_: inferring verification from `emailVerified` or from the presence of a school-looking address; unlocking the name for support cases outside superadmin

**YTÜ-linked**:
A User whose university, faculty and department follow the YTÜ Microsoft login. Core alone decides it: the first token (or the one-time backfill of Keycloak attributes) carrying the `university` attribute that the OBS login writes sets `users.ytu_linked`, and a token without the claims (Account center's never has them) does not clear it. From then on every YTÜ login writes the current university and department (program codes and space-less names cleaned, an unknown code left empty), and faculty comes from core's department → faculty table. The three fields are read-only for the person and for admins: core refuses a change with `409 ytu_managed_field`, and Account center shows them with "YTÜ hesabından gelir". Account center reads core's `ytuLinked` and never decides this itself. In practice these are the same people as a Verified YTÜ account, but the decision rests on the attribute core can see, not on the federated link. Adding a person who is not YTÜ-linked to a Privileged root or below shows a warning in the admin panel but is never refused; whether the warning was confirmed goes into the Team audit record (ADR-0080).
_Avoid_: deciding it from `schoolEmail`, the OBS federated link or the current request's token; an admin override of the three fields (the next login would put them back); storing an unknown program code as the department; refusing a non-YTÜ-linked account a management group

**School e-mail**:
The YTÜ address proven by the YTÜ Microsoft link: the `schoolEmail` user attribute (kept in sync from Microsoft on every YTÜ login) and the `school_email` token claim. Immutable by the person.
_Avoid_: `school_email` as the attribute name or `schoolEmail` as the claim name; self-editing it; treating it as the Primary e-mail by definition

**Personal e-mail**:
An address the person proves by typing the short-lived code mailed to it, in one of three places: in Account center while signed in as themselves, at Self-registration in the sign-in session that asked for the code (the address then also becomes the Primary e-mail), or on the one-time offer at the end of a first YTÜ login, in that sign-in session (the School e-mail stays the Primary e-mail). In each case the code only ever confirms the requester's own pending change. An address on a YTÜ school domain (`std.yildiz.edu.tr`, `yildiz.edu.tr` or a subdomain of them) is never a Personal e-mail, because it may close after graduation; nor is an address on the club's own domain (`yildizskylab.com` or a subdomain), because its mail lands in the shared Club mailbox. Stored as the `personalEmail` user attribute. May be removed by the person. One-time exception (A1c, 2026-09): a pre-v2 primary address that Keycloak had already verified by link was adopted as the Personal e-mail; an unverified one is proven with the same code. An admin may also set it from the person card and vouch for it or send it a verification link (ADR-0083); the code stays the person's own path.
_Avoid_: counting it proven without the code, the admin's vouching or the admin's verification link; accepting a YTÜ school-domain or club-domain address; a verification link that works without the requester being signed in, other than the one an admin sends (ADR-0083); a second `email` claim for it; writing it through Account REST

**Primary e-mail**:
The one of School e-mail and Personal e-mail the person has chosen; stored as Keycloak `email`, so it is what tokens, core, SkyNotify and notifications see. Either address signs in, and so does a Club e-mail, which is never the primary. No address on the club's domain (`yildizskylab.com` or a subdomain) can be made the primary; an account whose primary is already there keeps it until its next sign-in, which requires changing it. Its starting value: an account opened by a first YTÜ login starts with the School e-mail, an account opened by Self-registration with its Personal e-mail. A YTÜ login never changes the primary of an account that already exists or is being linked.
_Avoid_: assuming primary equals school; services learning both addresses; login that only accepts the primary; overwriting an existing account's primary on a YTÜ login; a Club e-mail as the primary

**Club e-mail** (Kulüp e-postası):
A person's active Club address as their account holds it: the `clubEmail` user attribute, a third e-mail beside the School and the Personal e-mail (ADR-0044, ADR-0100 addendum 2026-12-03). Only SkyMail writes it, through the separate `sky-club-email` provider (in the same Keycloak image as the sky-account SPI, with its own guard), which accepts only SkyMail's service account (`skymail-service`) and touches nothing else on the account; SkyMail keeps it equal to its own mapping, retries and reconciles nightly. It exists only while the address is active: a pending, released (12-month quarantine), available or removed address is not on the account, and releasing the address removes it. The person sees it read-only in Account center; neither the person nor an admin edits it. It signs in like the School and Personal e-mail (password, Login code and the reset-password step take it), counted only on the club's domain; an input that names two accounts is refused as an unknown username. It is never the Primary or a Personal e-mail, and no account mail goes to it: the reset link, Login codes, Sudo mode codes and security mail go to the Primary e-mail (Login code fallback as in Login code); verification codes go only to the address being proven, never to a Club e-mail; and the reset page never says whether the typed address belongs to anyone or where the mail went. It is not a token claim and not an address in an Erasure command.
_Avoid_: `club_email` as the attribute name or a token claim; letting the person, an admin or Keycloak Admin REST write it; a Keycloak user-management role for SkyMail; keeping it on the account after the address is released; mailing a reset link, a code or a security notice to it; making it the Primary or a Personal e-mail; the legacy `skyMail` attribute as its store

**Self-registration**:
Opening a SKY LAB account without YTÜ through the single "E-postayla devam et" door: a person with no account proves an address with a Login code and then gives a first and last name; no password is asked. The address becomes both the Primary e-mail and the Personal e-mail. It is not offered for YTÜ school domains (`std.yildiz.edu.tr`, `yildiz.edu.tr`); that person is sent to the YTÜ Microsoft login. Nor for the club's own domain (`yildizskylab.com` or a subdomain): no sign-up code is mailed there, and the screen is the same. It grants no rights: groups and roles are the realm defaults, and membership stays an admin decision (a Team manager's: an add, an accepted Invitation or an approved Access request, ADR-0084). The account is not a Verified YTÜ account until YTÜ is linked. Right after it, the sign-in flow offers once to link YTÜ and to add a passkey or a password; each can be skipped. See ADR-0063.
_Avoid_: Keycloak's built-in registration page (`registrationAllowed`); verifying the address with a link; asking for a password at registration; opening the account before the code is verified; a school-domain or club-domain address as a self-registered address; treating a self-registered account as a Member

**Login code**:
A six-digit, single-use code that Keycloak mails for signing in or Self-registration. It works only in the sign-in session (browser and tab) that asked for it, lives ten minutes, dies after five wrong tries, and only its salted hash is stored; a wrong code counts toward Keycloak's brute-force lock. An account gets about ten wrong codes a day (a few more when several sign-in sessions guess at once): past that no code is mailed to it until the day ends, codes already mailed are no longer checked, and the screen does not change. For sign-in it goes to the account's Primary e-mail (the School e-mail if there is no primary); for Self-registration it goes to the typed address. It is a first factor: a person with TOTP is still asked for TOTP after it. The address screen looks the same whether or not an account exists, and sending is limited per address, per sign-in session, per IP class (never storing the IP) and overall. See ADR-0063.

The additional per-account consecutive limit is 100, stored in the database under the same user-row lock for reads, increments and resets; it survives day changes, replicas and restarts. At 100, new mail and code comparisons stop with the same generic response and one person-free ADMIN alarm. Any completed successful LOGIN resets it; a partial code/TOTP proof does not. It covers LOGIN codes, existing-account proofs through Self-registration, and existing-account LINK codes, including a fresh check in the separate link callback. Password/passkey/native YTÜ recovery remains available. No account counter is created for an address without an account. Only a realm/user-bound maintenance SQL reset is supported outside a successful LOGIN; Account/UserProfile APIs cannot reset it. This addition was implemented and locally verified on 2026-10-16; required CI, independent final review and rollout remain pending. New alarm-template seeding and all Keycloak instances on the new SPI precede enabling Self-registration, together with its other prerequisites (ADR-0063, item 6).
_Avoid_: magic link; the code in the subject line; letting it skip TOTP; saying whether an account exists before the code is verified; telling the person that the per-account ceiling was reached; treating it as a 2FA step for a person with a password or passkey

**Permissions view**:
The read-only, human-language rendering in Account center of a person's teams, leadership, privilege level and application permissions (client roles), with technical codes collapsed. Changes are made in the admin panel, by Privileged people or by a Team manager for their teams (ADR-0065), never here.
_Avoid_: raw role codes as the primary UI; showing realm roles; editing groups or roles from Account center

**Passkey RP ID**:
`yildizskylab.com`, the WebAuthn relying-party id used for every SKY LAB origin so one passkey works on `e.`, `my.` and in-product WebViews.
_Avoid_: `e.yildizskylab.com` as RP ID; per-host passkeys

**SkyPass**:
A Member's club membership card (name and skyNumber on the face, no photo); door proof is SkyPass QR from sky-app or Wallet, or a bound Student card tapped at the door. Apple Wallet and Google Wallet are a required substitute when sky-app is not installed, and are not SkyPass itself.
_Avoid_: Wallet as a synonym for SkyPass; treating SkyPass as parked until another conversation; treating Wallet as optional, patron-only, or visual-only; treating a bound Student card as needing sky-app at the door; putting a photo or profilePicture on SkyPass; treating SkyPass as a student ID with photo

**Event**:
A named club happening that may span several calendar days (ARTLAB, Gecekodu). Tickets and the Attendance rule belong to the Event, not to one day. Its `active` field is not stored: it is derived as "Published and not yet ended" and keeps its name and type for old clients (ADR-0066).
_Avoid_: treating one calendar day as the Event; treating EventDay as the Event; treating `active` as a stored flag or writing it from a client

**Event status**:
The one stored state of an Event: Draft, Published or Cancelled (ADR-0066). Ended is not stored; it follows from the dates (end date, else start date plus one day; an Event with no dates never ends). A Draft is seen only by those who may edit the Event, and read-only by DK: public reads, sky-app, the site and the door get 404, and no self-apply or Check-in is written. Published goes back to Draft only while it has no Ticket and no Check-in. Cancelled can always be undone back to Published (ADR-0066, 2026-10-19): the Event stays visible, new applies, Check-ins and Certificates stop, and nothing is deleted or closed for good: Tickets, applies, Check-ins, competitors and issued Certificates stay, queued certificate jobs wait, and Competitions cancelled with the Event go back to their earlier state when it is undone. When cancelling, the organizer chooses whether core mails the Ticket holders (on by default); when undoing a cancellation that was mailed, whether core mails them again that the Event is back (on by default). Status changes only through its own transitions, never through the Event body. Archiving is a separate axis (Deletion lifecycle) and is allowed only on a Draft, except that YK and ADMIN may archive a Published or Cancelled Event.
_Avoid_: a stored "ended" status; changing status from a `PUT`/`PATCH` body; cancelling a Draft instead of deleting it; deleting a Published Event as an organizer; showing a Draft to old clients without a badge; deleting or closing anything when cancelling; letting DK act on a Draft

**Registration closure**:
An Event's applying closed by hand or by a deadline, separately from Event status (ADR-0066, 2026-10-19). While closed, self-apply is refused; a Forms response writes a Ticket only if it was submitted (`submittedAt`) before the close, otherwise it stays in Forms and the organizer can add the person from the panel (ADR-0066, 2026-10-21). Core decides this from the response event; Forms never learns of the closure. A Cancelled or ended Event is closed anyway; a Cancelled or ended Event takes no Ticket from any Forms response (ADR-0069, 2026-11-22).
_Avoid_: using Event status or `active` to close applying; treating a closed Event as unpublished; judging a Forms response by its approval time (except on an ended Event, judged when core reads the response: ADR-0069, 2026-11-22); answering Forms with a closure status code (`409 registration_closed`)

**Event copy**:
A new Draft Event made from another Event in one transaction (ADR-0066). Structure comes over: details, cover, capacity, Attendance rule, an Event-scoped certificate template binding when the caller may bind it, and an independent copy of its Event template (ADR-0038 addendum 2026-11-25), the Ticket theme and the Entry mode, EventDays and Oturum rows, with all dates shifted by the gap between the chosen new start and the source start. People and history never come over: Tickets, Check-ins, Certificates, competitors, mail lists, gallery and files. Door staff come only when the caller may assign them and asks. Competitions and their Stages come only when asked, as Drafts, without Entrants, submissions, adjustments or results. The copy may go to another Owner team the caller may create Events in, when the caller may also edit the source Event. Form slots start empty, because a Form has one current Short link and sits in one current Event only (ADR-0069, 2026-11-22); a new Form is made from the old one in Skyforms instead. The same goes for Feedback forms; the Feedback mode comes over (ADR-0069).
_Avoid_: copying a Form slot or a Feedback form onto the copy; copying Tickets or Check-ins; publishing a copy directly; copying into another team on read rights alone

**Event QR**:
A shared event **poster** QR the **attendee** scans to join (`dahil olmak`). If they have no Ticket, that scan is Walk-in. Staff does **not** scan the poster; it has no person id and is not a door credential. Oturum QR is the same family (attendee scans a shared code) but marks Check-in for that talk, not join, and never writes a Ticket.
_Avoid_: treating Event QR as the membership card; treating a poster Event QR as a person credential; staff scanning the poster at the door; treating poster apply vs door as unsettled; treating an Oturum QR as this join poster; treating Walk-in as a staff scan of the poster

**EventDay**:
A calendar day of an Event (already exists). Not a talk. ARTLAB this year has two EventDays.
_Avoid_: treating EventDay as oturum, session, or a talk (that lock is **retracted** 2026-09-17); counting EventDays for a certificate ratio; one Check-in per day when the day has many Oturum

**Oturum**:
A talk or slot **on an EventDay**. Many per day. English name in the model is Session — already the schedule table `sessions` under EventDay (`core-backend/db/migrations/20260916180000_create_schedule.up.sql`); Check-in binds to that row. ARTLAB used to be one day with five Oturum; this year day 1 had five and day 2 had three (eight total). Operators add and edit talks only on the Event hub; there is no global Oturum product page.
_Avoid_: using Oturum for a Sign-in session; treating EventDay as Oturum; treating Session as agenda-only and not yoklama; treating a calendar day as one talk; inventing a second talk entity beside schedule Session; a global `/sessions` catalogue as a second editor

**Oturum QR**:
A shared QR for **one Oturum** the attendee scans with their own phone during that talk to Check-in their Ticket (same family as Event QR: attendee scans, no person id). Not an EventDay QR. It rotates and is signed (ADR-0082): the guest door QR's key and address with a use class signed into the token, 60 seconds of life by default (an Attendance display link may stretch it to 180 for stream delay), a new code every 15 seconds, valid only in the Oturum's window, opening `/kapi/{oturum}?dq=…`. It is shown on a projector or in OBS through an Attendance display link, never printed. A Guest checks in there with the Ticket page's key or e-mail, a Member with the key or an account e-mail, or with sky-app's QR scan. It works in both Entry modes and writes that day's Venue entry too when missing. A person with no Ticket is shown how to register; it writes no Ticket. Sharing a photo from the room works only for seconds. The old static code stops writing attendance once `SESSION_QR_MODE=qr` is on.
_Avoid_: treating this as EventDay check-in; staff scanning the projector; a Typeform on the projector; treating this as the Event poster (join); a new attendance row per scan of the same Oturum; a printed static Oturum QR as attendance proof; this QR writing a Ticket (Walk-in); putting the attendance screen on a live-stream scene

**Entry mode** (Kapı düzeni):
An Event setting that decides what a staff scan at the door writes (ADR-0082). `per_session` (the default): a Check-in for the current Oturum. `venue`: one Venue entry per Ticket per EventDay, for events where people pass one door once and then move between talks in the same space (ARTLAB). The Oturum QR and the Desk work in both modes. It is structure, so an Event copy keeps it.
_Avoid_: door layout as a per-Oturum or per-staff setting; a mode toggle on the Staff scanner; treating `venue` as switching attendance off

**Venue entry** (Alana giriş):
The mark that a Ticket passed the door on one EventDay, one per Ticket per EventDay (ADR-0082), with its source: `scan` (staff scan), `desk`, `attendance` (written by an Oturum Check-in that found none) or `walk_in` (the door registered the person, Walk-in). It counts people in the venue and stops a forwarded Ticket from passing the door twice that day. It is not attendance: Attendance rule, certificates and Feedback forms count Check-ins only. A missing Venue entry never refuses a Check-in. The one exception is an Event with no live Oturum (none, or every one cancelled or archived): there the Event is the one counted unit and a Venue entry is its attendance for the certificate (ADR-0026 ek, 2026-11-25).
_Avoid_: counting it for a certificate on an Event that has a live Oturum; calling it an EventDay Check-in (that grain was retracted 2026-09-17); refusing attendance to someone not scanned at the door; a second Venue entry for the same day

**Attendance display link** (Yoklama ekranı bağlantısı):
A link that shows the current Oturum QR full-screen on a projector or an OBS Browser Source without a staff login, `yildizskylab.com/ekran/{key}` (ADR-0082). Door staff open it for one Oturum, or for the Event so it follows the schedule clock (ADR-0027); on overlapping talks it shows no QR and asks for an Oturum-bound link. The key is 128 random bits, stored only as a hash and shown once. The link lives until the Event's end plus 12 hours and can be revoked; each QR it shows lives 60 seconds, or up to 180 (`ttlSeconds`) for stream delay. Its tokens carry the `display` use class, so they get their own, larger use limit. Anyone who opens it can check in, so it stays off live streams.
_Avoid_: putting it on a live-stream scene; a staff login inside OBS; a link that never expires; themed or coloured QR modules on the screen

**SkyPass QR**:
The Member's Istanbulkart-style credential: the Member shows it, staff scans it. In sky-app it refreshes every open; the Staff scanner verifies the signature on-device (authenticity does not need a mint or core call), settles check-in online, and if core is unreachable accepts a valid unexpired signature as a Queued check-in. Wallet shows the same scannable credential on platform terms: Google TOTP every 60 seconds, Apple a signed barcode with about 5 minutes `exp` if a PassKit update did not arrive. A Google Wallet code (`SPW1:<pass id>:<8 digits>`) is a TOTP, not a signature, so core verifies it online only: one use at the door (a scanned code is spent even if the check-in then fails; the next code comes within a minute), and no Queued check-in when core is unreachable. A 5-minute Apple code is valid at the door if unexpired and signed.
_Avoid_: forgeable `SKYPASS:{skyNumber}:{name}`; treating a decorative card-back pattern as this credential; treating Wallet barcode rotation as the same every-open lock as sky-app; treating the door as SkyPass-QR-only; treating authenticity as a mint or core round-trip; treating the door as concert fail-closed when core is down; refusing a signed unexpired Wallet code because its window is longer than Google's; calling the Google Wallet code signed or verifying it on the scanner; queuing a Google Wallet code while core is down

**Ticket QR**:
The code of one Ticket, one per Ticket for Members and Guests alike, which the attendee shows at the door (ADR-0082). It is a signed, static ES256 JWT (`kid=tk-e1`, published in the same JWKS as SkyPass QR) carrying the Ticket, the Event, a QR version and an expiry of the Event's end plus one day; it carries no name, e-mail or phone. Mail, PDF, Ticket page and sky-app show the same valid code (same payload and validity; the ES256 signature bytes, and so the QR pattern, may differ between renderings); it does not rotate. If the Event moves, the expiry follows the new dates; the `event.updated` mail is to carry the ticket link and the new code (not yet built, ADR-0082; sent only while `EVENT_UPDATED_NOTIFICATION` is on). If the SkyPass key is ever rotated, the ticket key gets a new `kid` and the old one stays accepted until the last ticket it signed expires (up to a year for an undated Event), its derived public key kept in OpenBao for that window. The Staff scanner auto-detects it on the same camera as SkyPass QR; both must work, and it follows the same on-device authenticity plus online settlement (Queued check-in when core is down) as SkyPass QR. A Member's SkyPass QR stays valid beside it; both write the same Check-in. Renewing the link from the panel raises the QR version, so the old code is refused online (`410 ticket_qr_superseded`); offline it may still pass, which fail-open accepts.
_Avoid_: treating this as the Event poster QR; treating staff door scan as SkyPass-only; treating a signed Ticket QR as mint-round-trip authenticity or concert fail-closed; one Ticket QR per User; a rotating Ticket QR in mail or PDF; putting a name, e-mail or phone inside the code

**Ticket page** (Bilet sayfası):
The club site page of one Ticket, `yildizskylab.com/bilet/{access key}`, open without login because a Guest has no account (ADR-0082). The link itself is the right to see the ticket: a 128-bit random access key. "Renew link" in the panel makes a new key, raises the QR version and mails the ticket again (old page `404`, old Ticket QR `410`). The key goes with the Ticket when it is archived or deleted; on Account erasure the Ticket is anonymised and stays, so the key is cleared and the QR version raised. It shows name, Event, Ticket QR, Ticket code and a PDF download, never e-mail or phone; the page and PDF use the Event's Ticket theme (a formal official-document look by default); the PDF is rendered by core on request and never stored. It answers `410` with no personal data seven days after the Event ends, `404` for a Draft Event, and hides the QR while the Event is cancelled. Same pattern as the Certificate page: UI on the site, a minimal public endpoint in core, `noindex` and `no-referrer`.
_Avoid_: a ticket page behind login for guests; a guessable or sequential key; keeping the access key on an anonymised Ticket; showing the access key in the panel; a page that stays open forever; storing the ticket PDF

**Ticket code** (Bilet kodu):
The short code printed under the Ticket QR, eight Crockford Base32 characters shown as `XXXX-XXXX` (ADR-0082). Desk check-in finds the Ticket by it, beside name and e-mail; dashes, case and look-alike characters do not matter. It is read out, not scanned.
_Avoid_: the Ticket code as a door credential; a check-in written from the code alone without staff; the access key or Ticket id as the code

**Ticket theme** (Bilet teması):
How an Event's Ticket page and PDF look (ADR-0082). The default is Kurumsal, the PDF v5 document (ADR-0082 addendum 2026-11-22): A4 pages headed by the SKY LAB mark, the club's name, the Ticket code and the page number; a band cut from the cover; the Ticket's grid beside the Ticket QR; the programme, at most two days side by side; the description; the Event's place with its Event map and a directions QR, always last; a footnote. The signature in the Ticket QR is the proof, not the look. An Event picks `ticketBrand`, the same key list and rule as a Form's `brand` in Forms (`null` = Kurumsal, an unknown key falls back to it), and an optional accent colour, else the cover's first colour. The logo is always the Owner team's. The theme catalogue lives in core because core draws the PDF; the site applies the same values. QR place and size are fixed.
_Avoid_: a free-layout certificate template for tickets; a per-Event logo upload; calling the decoration a security feature; core reading a Form's brand from Forms; theming the QR modules; instructions in the ticket's text

**Event map** (Etkinlik haritası):
The picture of an Event's place, drawn once by core when the place gets a point (latitude and longitude, beside the place's name) and kept as an `event_map` Media (ADR-0082 addendum 2026-11-22). The data is the club's own OpenStreetMap extract, a Map region; the credit "© OpenStreetMap contributors" goes under it. The ticket PDF and the Ticket page show it; a new point draws a new one.
_Avoid_: a map service's static map stored on our side; drawing it again for every ticket; a map without its credit

**Map region** (Harita bölgesi):
One extract of OpenStreetMap the club keeps, a PMTiles archive in the public bucket with a name and a bounding box (ADR-0082 addendum 2026-11-22). Istanbul first; an ADMIN asks for more in the panel and core extracts them from the latest Protomaps build. A point is drawn from the smallest region that holds it; outside every region an Event has no Event map.

**Wallet**:
Apple Wallet or Google Wallet as a SkyPass QR surface for Members without sky-app; the pass face is name and skyNumber, no photo, matching SkyPass. Opening the pass must show a scannable SkyPass QR: Google Wallet rotates on-device (`rotatingBarcode` TOTP, 60-second period; verified online only, see SkyPass QR); Apple Wallet has no on-device rotate — PassKit `webServiceURL` so the device can pull a fresh signed barcode, with signed `exp` about 5 minutes if an update did not arrive. Apple VAS / Google Smart Tap is a later certified-terminal slice after physical Student-card NFC, and is not the staff camera or staff-phone NFC.
_Avoid_: Wallet as a synonym for SkyPass; treating Wallet as optional or visual-only; claiming Apple VAS or Google Smart Tap works on a staff phone or phone camera; treating Wallet NFC as the first NFC cut; using Google's 3-second transit example as the club period; APNs-pushing a new `.pkpass` every 60 seconds; putting a photo on the Wallet pass; treating Wallet as a student-ID-with-photo

**Student card**:
A physical campus ISO 14443-A card (YTÜ Mifare Classic etc.) bound to a Member from a phone as a unique UID column on the Go User shadow (one card one user; rebind replaces; not a Keycloak attribute). At the door that same plastic card is a check-in credential (a cloned Mifare UID is accepted as sufficient): the tap is an online postgres lookup of the bound UID to the User, not Keycloak Admin API and not an on-device-signed QR; attendees who have one do not need sky-app or Wallet QR. The Privileged admin user card may show the UID read-only; bind stays sky-app / SkyPass.
_Avoid_: treating this as Apple VAS or Google Smart Tap; treating the in-app UID poll as already persisted; treating Wallet NFC as this card; treating a cloned UID as invalid; treating Student-card tap as decoration while QR is the only real proof; treating Student-card tap as on-device-signed like SkyPass QR; treating a last-known UID cache as locked; storing the UID in Keycloak; looking the tap up via Keycloak Admin API; putting the UID on the public roster; a bind UI in superadmin

**Door NFC reader**:
The door-side ISO 14443-A reader for a bound Student card: optional staff-phone NFC in sky-app, plus a dedicated USB/door reader. Both if possible; the dedicated reader is the guaranteed path when staff-phone NFC is unreliable (especially iOS). Staff phones cannot tap someone else's Apple Wallet or Google Wallet pass (certified Apple VAS / Google Smart Tap terminal, later slice).
_Avoid_: treating the Member's phone as the turnstile for plastic cards; treating staff-phone NFC as the only door path; treating a dedicated reader as optional when staff-phone NFC fails; treating staff-phone NFC as Wallet tap; treating a generic UID reader as VAS/Smart Tap

**Staff scanner**:
The sky-app door screen (Mobile Lab implements; this platform cutover does not). One camera, no mode switch: auto-detects both SkyPass QR (sky-app or Wallet) and the attendee's Ticket QR, verifies a signed QR on-device (a Google Wallet code is a TOTP and goes to core online), settles online (`içeri al`) a Check-in for the **current Oturum**, or with Entry mode `venue` a Venue entry for that day (schedule-clock when that EventDay’s talks do not overlap; staff **pick** when they overlap or the clock is wrong), and records a Queued check-in if core is unreachable. Both QR types must work. Staff do not scan the Event poster QR or the Oturum QR. Optional staff-phone NFC for a bound Student-card UID (online postgres lookup); dedicated USB/door reader is the fallback.
_Avoid_: a mode toggle between QR types; two QR cameras; scanning the Event poster QR or Oturum QR at the door; treating a talk-time scan as EventDay-only; clock-only when talks overlap; pick-only on a sequential day; treating ticket-QR auto-detect as unconfirmed; treating the door as SkyPass-only; treating this camera as the only Student-card path; treating superadmin or a new Go-owned app as this UI; treating authenticity as a core or mint hop; treating the door as fail-closed when core is down, except for Google Wallet codes

**Check-in**:
The settled mark that a Ticket attended one **Oturum**. Attendee Oturum QR, staff SkyPass/ticket scan, Student-card tap, and Desk check-in all write this same mark (with Entry mode `venue`, a staff scan writes a Venue entry instead, and a Check-in also writes that day's Venue entry when missing); a second scan of the same Oturum is a duplicate, not a second count. Guests identify by email once on the guest Ticket, then Check-in that Ticket per Oturum. Every Check-in and Venue entry keeps how it was written and, when Door staff wrote it, who (cleared on Account erasure). One the door takes back is not deleted: it moves, in the same transaction, to the door's taken-back record (`door_undos`) with when and by whom, and only what stands is read; scanning again writes a new mark (ADR-0095).
_Avoid_: deleting a Check-in or Venue entry the door takes back; a status column on the live mark for it; counting emails; counting EventDays; treating EventDay as the grain (retracted 2026-09-17); treating a Venue entry as a Check-in; a Typeform as the attendance ledger; treating a Queued check-in as already settled; UUID as the operator's primary success label

**Queued check-in**:
A door check-in the Staff scanner holds after accepting a valid unexpired signed SkyPass QR (in-app or Apple Wallet) or signed Ticket QR while core is unreachable, then syncs later; duplicates are reconciled after sync. Club/campus fail-open, not concert fail-closed. The scanner side is Mobile Lab's; core's door endpoint will take the scan time as an optional `scannedAt` (ADR-0022, 2026-11-24; core work open).
_Avoid_: refusing a valid unexpired signature because core is down; treating the queued accept as a settled core count; queuing a Google Wallet code (a TOTP, online only)

**Door staff**:
A User allowed to check attendees in at an Event on their own phone, and to register a Walk-in there (ADR-0093). Leaders of the Event's organizer teams (the Owner team and Co-organizer teams, ancestors included), Co-organizer people and Privileged people always may (A); Privileged people and the Owner team's Leaders (ancestors included) may also assign specific people for that Event (B); a Co-organizer cannot assign (ADR-0092). Ordinary members, of a `members` Co-organizer team too, need B unless the team their level comes from has Team door scan on; membership of a `leaders` Co-organizer team gives no door right. Who reads the Event's Tickets sees, per Door staff, the entries, Walk-ins, Check-ins and marks taken back, and the first and last time; Door staff see only their own (ADR-0095).
_Avoid_: treating door check-in as Leader-only; letting a Co-organizer assign Door staff; treating door check-in as a per-Event roster only; treating every Owner-team member as Door staff by default; treating superadmin as the door UI; a new Go-owned door app; club-issued devices as the default

**Team door scan**:
A Group attribute on an Owner team, same pattern as Public listing, default off. When on, members of that team may check attendees in at the Events where that team is an organizer team (the Owner team or a Co-organizer team) without the per-Event Door staff roster. The setting is read from the team the person's level comes from, and never from a Co-organizer team whose management choice is `leaders` (ADR-0092).
_Avoid_: treating this as on by default; treating every Owner-team member as Door staff; treating Public listing as this grant

**Team setting** (Ekip ayarı):
A Team's own setting, kept as an attribute of its Group and written through core by the Team manager (ADR-0065 addendum of 2026-10-25). A Team setting a Leader writes may only narrow what the Team's members may do; one that widens a right stays Privileged's, like Public listing and Team door scan. The one exception is the competition-management setting (ADR-0065 addendum of 2026-10-31). Unset or unreadable means the default. Each change is a Team audit record row with the old and new value. Sub-teams do not inherit a setting.
- `members_manage_competitors`: retired (2026-11-23, ADR-0068 addendum). core no longer reads it; a value left on a Group has no effect. Adding, editing or removing someone else as a competitor (Competitor or Entrant) is for those who manage the Team's Competitions only; a plain member adds and removes only themselves. Being able to edit the Event (Event policy, for example Gecekodu members) is not enough (ADR-0068 second addendum of 2026-11-23).
- `team_competition_manage` ("Yarışmaları kim yönetir"): off by default, only organizers manage the Team's Competitions; on ("Tüm üyeler"), the Owner team's members, its Sub-teams' members included, manage them too, but do not archive or restore them, assign staff or change Series settings. Unreadable means off (ADR-0068 addendum; core #336, not live yet).
_Avoid_: a Leader-written setting that widens a right, other than the competition-management setting; inheriting a setting from a parent team; a second table beside the Group's attributes

**Group**:
A Keycloak group in the realm tree, identified by path (for example `/UYELER/ARGE/WEBLAB`). Team membership, leadership, privilege, public listing, and team door scan all come from this tree and its attributes. A parent roster is that tree: people in subgroups appear on the parent because they sit in those subgroups.
_Avoid_: LDAP group, role as a duplicate of the tree, a second membership flag besides the tree

**Source group**:
The Group a User is actually in when they appear on a parent roster. Direct members of the parent have that parent as source; nested appearance has the subgroup they sit in. Removing them from the parent roster removes that source membership.
_Avoid_: inherited flag, nested member flag, a second membership record on the parent

**Realm role**:
A realm-wide Keycloak role. Only `default-roles-e-skylab` and Keycloak's built-in roles (`offline_access`, `uma_authorization`) remain in the e-skylab realm; no new realm role is created. The Java era's realm roles (ADMIN, YK, DK, USER, team names, `<TEAM>_LEADER`) are taken off Groups and people and then deleted (ADR-0076). Until then core treats every realm role as an admin role.
_Avoid_: realm role as a copy of a Group; reading a realm role for authorization; a new realm role for an application permission

**Client role**:
A permission that belongs to one application (for example `core` `url:create`, `skyforms:form:manage`, or `cms:access`). In code it is mapped to Groups in three places: a Privileged root, a top team's Leader group, or a Role group (ADR-0076). Behind the `APP_ASSIGNMENTS` flag (off by default), ADMIN and YK may also assign an app role from the admin panel's Apps page (Uygulamalar) to a team, a sub-team, their Leader group or a person, as in Entra's "Users and groups"; every change is a Team audit record row. An admin role stays only in a Privileged root, a Role group or a top team's Leader group, in code, and the panel shows those mappings locked (ADR-0076, 2026-11-24 addendum). Service accounts hold their own roles directly; such a role is an Application permission. Mappings are managed from the SKY LAB admin UI, not Keycloak's console. A new role is named `resource:action[:scope]`, lowercase ASCII with hyphens inside words; a client whose roles carry a prefix (`skynotify:`, `skyforms:`, `place:`, and `skymail:`, which passed to the club mailbox with the name; ADR-0091, ADR-0100) keeps it, a new client takes none, and no new `*` role is created (a named composite instead).
_Avoid_: client roles as the way to represent a team; an admin role on a person or a team Group; mapping a role to `/UYELER`, an area or a YK office group; realm roles; `skylapp` client roles after Java is gone

**Application permission** (Uygulama izni):
A Client role held directly by a service's service account that lets that service call another service's endpoint, as in Microsoft Graph's application permissions (for example `members:read` for SkyMail on core, `skynotify:account:erase` for core on SkyNotify). The endpoint is an ordinary `/v1` route listed in the API documentation with its role; it accepts only a service account token (`client_id` equals `azp`) and rejects a person's token even when it carries the role (ADR-0101). Callers reach it through Docker DNS (ADR-0016).
A role meant for services only never goes to a Group, a composite or the default role; `users:read` is shared with people, but such an endpoint still takes only a service account token.
_Avoid_: `/internal` routes or network location as the guard for a new service-to-service endpoint; mapping a services-only Application permission to a Group, a composite or a default role; accepting a person's token on such an endpoint

**API reference** (API belgesi):
The one page at the root of `https://api.yildizskylab.com` (sandbox: `sandbox-api.`) that documents every endpoint callable from outside: core and SkyNotify today, Forms and inscribed when their owner publishes a document. Each service serves its own OpenAPI 3.1 document from its own binary (core `/v1/openapi.json`); the page reads them at run time and keeps no copy. Every operation names whether a person's sign-in or an Application permission calls it. "Try it" uses the person's own token through the public `api-docs` client (ADR-0102).
_Avoid_: a copy of a service's OpenAPI document in another repository; documenting product BFF routes (`my.`, `admin.`, the SkyMail web `/api`) or `/v1/metrics`; a shared client secret on the page

**Role group** (Rol grubu):
A leaf Group under `/ROLLER` named `<APP>-<ROLE>` (for example `/ROLLER/SKYNOTIFY-MAILS-APPROVE`, `/ROLLER/FORMS-ALL`) that carries exactly one client role of one client. The name is derived mechanically from the role value; the shown name says it in Turkish. It is how one person gets an admin role of an application outside their team position (the other places for an admin role are a Privileged root and a top team's Leader group): they are added to the Role group from the admin panel, which writes the Team audit record (ADR-0076). An app role that is not an admin role can also be assigned to the person directly from the Apps page. Entra's security group for an app role. A Role group holding an admin role is a Protected group.
_Avoid_: an admin role assigned to a person directly; a Role group with sub-groups or several clients' roles; a team code in its name; a per-person bundle of roles without the app owner's decision

**Resource server**:
The Keycloak client that stands for one API process. Core's resource server is `core`. A token is for core when `aud` contains `core`. Core reads roles only from `resource_access.core`.
_Avoid_: unsigned JWT as an auth path; aggregating `skylapp` (or any other client) roles; treating `azp` as audience for core

**Sign-in session**:
A person's signed-in state with SKY LAB: their single sign-on session at Keycloak together with each application's own session that rides on it. In Turkish, "giriş oturumu".
_Avoid_: "oturum" on its own (that is a talk on an EventDay, see Oturum); treating an access token or its cookie as the session

**Group overage**:
The state where a person is in more Groups than a token carries (above 30 paths). Their tokens carry a marker instead of the group list, and a service that needs their Groups asks for them.
_Avoid_: reading a missing group list as "no Groups"; cutting the group list short

**Promote**:
Granting Member status by placing a User into the right Keycloak groups. No directory write. Privileged people promote anyone; a Team manager adds any enabled account to a team they manage (ADR-0065), or the person accepts an Invitation or has an Access request approved (ADR-0084); either way the person gets the team-membership mail.
_Avoid_: promote to LDAP, federation link

**Privileged**:
Membership in one of six fixed roots or a subgroup under them: `/ADMIN`, `/YK`, `/DK`, `/UYELER/ADMIN`, `/UYELER/YK`, `/UYELER/DK` (ADR-0065); the list is to be narrowed to the three that exist, `/ADMIN`, `/UYELER/YK` and `/UYELER/DK` (ADR-0076; until then core's default lists six). The match is anchored to those paths; a group elsewhere that happens to be named `ADMIN`, `YK` or `DK` is not Privileged. These people can manage club resources regardless of team ownership; DK's roots are reader roots (Privileged reader, ADR-0077). Adding or removing a person mails ADMIN, the root's members and the person (ADR-0080). The master realm's console groups (`/KONSOL/…`) are Keycloak administration, not Privileged: core neither reads nor changes them. The target is still the roles-only mode of ADR-0059.
_Avoid_: superuser, admin role (unless you mean the `ADMIN` group itself); deciding privilege from a group name anywhere in the path; treating a console account as Privileged

**Privileged reader**:
A member of a reader root, by default DK's (ADR-0077). Stays Privileged for everything that names a Privileged Group (Protected group, membership mail, reserved names), but core's Privileged shortcut allows them only reads; every write is refused whatever roles their token carries. In the roles mode their reads come only from `global:read` (Entra's Global Reader), in the groups mode from the reader root; the Team audit record comes from `audit:read`; in Forms a read-only `skyforms:read-all`. DK's membership is changed by ADMIN and YK. What is the person's own stays theirs: own short links, own profile, the Team they lead.
_Avoid_: giving DK a write role in any application; treating `global:read` as `audit:read`; letting DK members change DK

**Team code**:
A team's Keycloak group name (`WEBLAB`). Owner team, the CMS Teams item key and Forms template matching all use it. New codes are ASCII capitals, digits and hyphens, at most 24 characters, and unique across the whole system regardless of case: realm groups, core records that name a team, and retired codes. A deleted or renamed code is never reused. Reserved names (`ADMIN`, `YK`, `DK`, `UYELER`, `LIDERLER`, `KOORDINATORLER` and codes named in core's rules) are created only by Privileged people at a root or by core's leader-assignment step. A Team manager renames a code only while no core record is bound to it; moving a team keeps its code. The name the site shows is a separate field (ADR-0065).
_Avoid_: two groups with the same code anywhere in the tree; reusing a retired code; treating the shown name as the code

**Team manager**:
Whoever may manage a team through core: its Leaders, the Leaders of any ancestor team, and Privileged people (ADR-0065). A Team manager adds and removes members, opens, renames, deletes (only when empty) and moves sub-teams, assigns Leaders to sub-teams, and edits the team's shown name, short description and logo. Moving a sub-team needs management of both the current parent and the target. Core decides with the Keycloak group id and the caller's current Keycloak membership, not the path in the token, and only core's service account writes to Keycloak. No approval step; every change goes to the Team audit record.
_Avoid_: Keycloak fine-grained admin permissions as the delegation path; a person's own token on the Keycloak Admin REST API; deciding from a token path that may be stale

**Protected group**:
A group that carries, directly or through an ancestor, any realm role or any client role that is not an app role (ADR-0065 addendum of 2026-10-12; the Java era's realm roles on groups, such as `USER` on `/UYELER`, leave in the role cleanup's F3, and delegation opens after it). Roles are classed by their (client, role) pair: app roles (bound to the holder or the holder's Teams, such as the team-bound certificate roles, one's own short links, the Forms seat, `content:read`) may be handed out by a Leader; every other client role is an admin role, a role nobody has classified included. Admin roles include core's Privileged permission roles, `audit:read`, `users:read`, a client's `client:admin`, a Keycloak management role, and `content:write` or `cms:access` on any client (site-wide write). Only Privileged people change its membership or role mappings; Team managers cannot (Entra's role-assignable groups).
_Avoid_: delegating membership of a group that grants privilege; classing a role by its name alone; treating an unclassified role as delegable

**Team audit record**:
Core's record of every team and group change, including refused writes: who, when, what, old and new value. It also records every change of an Event's Co-organizer list and of a Co-organizer team's choices, and the Co-organizers an Event copy carries over (source `copy`) (ADR-0092). If it cannot be written, the change is not made. It stores only the actor's id; name and e-mail are resolved on read, and never after Account erasure. Kept 3 years. Read with core's `audit:read` role, given to the ADMIN, YK and DK roots (ADR-0065, ADR-0077). Console changes are to be added from Keycloak's admin events with the console as their source (ADR-0079; not live yet).
_Avoid_: Keycloak admin events as the audit trail (the actor is always core's service account, and they last 30 days); storing names or e-mails in the record

**Console change** (Konsol değişikliği):
A change of Groups, memberships or role mappings made in Keycloak's admin console instead of the admin panel, recognised by an admin event whose authentication comes from the master realm. Core reads these events every few minutes, writes them to the Team audit record with the console as source and sends the same mails a panel change would; it never undoes them (ADR-0079; not live yet: until then console changes are reported by hand the same day). The console is for identity-provider, client and token settings and emergencies; console accounts live in the master realm, one per person, and write through `/KONSOL/<REALM>-<RIGHT>` groups (ADR-0076).
_Avoid_: making membership changes in the console as routine; a person's everyday e-skylab account in the console; Keycloak's 30-day admin events as the only record

**Management membership** (Yönetim üyeliği):
A direct membership of a Privileged root other than ADMIN or a Group under it (YK, YK's office groups, DK), or of a team's `LIDERLER` or `KOORDINATORLER` group. It has a Membership term; ADMIN's trees and ordinary team membership have none (ADR-0078; live since 2026-11-08).
_Avoid_: putting an end on ordinary membership; counting ADMIN as a management membership

**Membership term** (Üyelik süresi):
Core's record of when a Management membership ends: the last day of the active Season (Europe/Istanbul), or none when there is no active Season. 14 days and 1 day before, the holder and those over them are warned; at the end core marks it expired, records it and lists it to ADMIN. An expired Management membership (Privileged roots and their Groups, a team's `LIDERLER` or `KOORDINATORLER`) is removed by core 30 days after the end, written to the Team audit record and mailed as in ADR-0080 (ADR-0078, 2026-11-24); until then it can be extended or handed over, and removal may also be done by hand from the admin panel. Extended or handed over only by someone who may change that Group's membership, never by the holder, and at most to the next Season's end or, with none defined, a year (ADR-0078; live since 2026-11-08).
_Avoid_: removing access on the end day itself; counting the term from the day of the add; keeping it in Keycloak

**Season handover** (Dönem devri):
The yearly change of YK, DK and team Leaders at a Season's end, done from the admin panel's hand over and extend screen. The next Season is created and made active before the handover, so new Management memberships get its end (ADR-0078; not live yet).
_Avoid_: handing over by letting terms expire; doing it in Keycloak's console

**Access review** (Erişim gözden geçirme):
A yearly review period that core opens 30 days before the active Season ends and closes at its end (Privileged people who may write, ADMIN and YK (ADR-0077), may also open one by hand, 3 to 60 days, one at a time). At opening it snapshots the items: direct ordinary memberships of a team or sub-team (reviewed by the team's Leaders, else the nearest ancestor's, else YK), `/ROLLER` memberships and apps' direct assignments to a person (YK), and `/ADMIN` (the other ADMIN members; with no other ADMIN member, YK). Each item is marked keep or remove; nobody decides their own item. Mails go at opening, D-14 and D-3; at D-7 undecided items are reported to the fallback reviewer; at close ADMIN and YK get a summary with counts only. An unanswered item stays. Remove decisions are applied automatically at close through core's audited writer, in the decider's name and only with the decider's current rights (`via = access_review`); a reviewer may apply their own earlier. Decisions are deleted 30 days after close; the count summary stays. Management memberships are not items; they are reviewed through their Membership term and the Season handover (ADR-0085, replacing ADR-0078 decision 6).
_Avoid_: removing members nobody reviewed; reviewing Management memberships twice; deciding one's own item; keeping keep/remove marks beyond 30 days

**Invitation** (Davet):
A Team manager's pending invitation of an e-mail address to a team or sub-team's own group (ordinary membership only; not Leader groups, Privileged roots, `/ROLLER` or a Protected group). Core keeps only an invitation record: no Keycloak account and no membership are created. The person signs in or self-registers and accepts in Account center; the membership is then written in the inviter's name, with the inviter's rights checked again at that moment (`member.add`, `via = invitation`). Acceptance needs an exact match with one of the account's proven addresses (verified Primary e-mail, the School e-mail of a Verified YTÜ account, a code-verified Personal e-mail). Valid 14 days; the mail (`club.team-invitation`) is the inviter's one-off transactional mail, not Contact consent, and tracked like every mail (ADR-0074 addendum 2026-11-24); it carries the privacy notice link, the date the address is deleted and a decline link that needs no sign-in. The address is kept in core only while pending; the record without it is deleted after 90 days. The response is the same whether or not the address has an account (ADR-0084).
_Avoid_: confusing it with Contact consent's Davet (invitation mails need that consent; a team invitation does not); creating an account or a guest at invitation; adding the person before they accept; accepting by a forwarded link without owning the address; telling the inviter whether the address has an account; inviting to a Leader group or a Privileged root

**Access request** (Erişim talebi):
A signed-in person's request, made in Account center, to join a publicly listed team or sub-team, with an optional reason of at most 500 characters. Whoever may change that group's membership (Team manager) decides in the admin panel; mail goes to the team's Leaders, else the nearest ancestor's, else YK, with one reminder on day 7; it expires after 14 days. Approval writes the membership in the approver's name (`member.add`, `via = access_request`) and sends the usual membership mail; denial and expiry are mailed to the requester. Limits: 3 open and 5 new per day per person, 1 open per target, 30 days before asking a denied target again. The reason is deleted when the request ends; the record after a year. The membership has no end and is covered by the Access review (ADR-0084).
_Avoid_: requesting in the admin panel; requesting a Leader group, a Privileged root, `/ROLLER` or a Protected group; an end date on the approved membership; a free-text denial reason

**Leader**:
Membership in a team's `LIDERLER` or `KOORDINATORLER` subgroup, matched as a whole path segment. A Leader is a Team manager of that team and everything under it, and a Leader of the team's Events and of its sub-teams' Events (ADR-0065). A team's Leader group is changed only by the parent team's Leader or by Privileged people: nobody makes themselves Leader or removes their own leadership, and a Leader cannot add co-leaders to their own team. Top-level team Leaders are set by Privileged people only.
_Avoid_: `*_LEADER` role, synthetic leader role; matching `LIDERLER` as a substring; letting a Leader change their own team's Leader group

**Owner team** (Sahip ekip):
The Keycloak group that owns a domain resource (an event, ticket, session, event site, a Form) when one exists, named by its Team code. Authorization checks whether the caller is a member or leader of that group; a Leader of one of its ancestor teams counts as its Leader (ADR-0065). An Event may have no Owner team; then only Privileged people may mutate it. Certificate-template resolution may use the Event and this string before falling back to the SKY LAB default; it never uses an EventType table. HTTP paths and query names use `ownerTeam` / `team`. A Form's Owner team is a field Forms keeps; the Forms-wide admin role sets any team, the Form's Owner only a team they are a member or Leader of. Whether its Leaders may mail the Form's respondents without being collaborators is Forms' rule to add if it wants (Forms' call, ADR-0087); a Leader never reads the Form's questions or answers through it, and like every sender sees the recipients, opens and clicks of their own send one by one in SkyNotify (ADR-0074 addendum 2026-11-24). Who leads a team is core's record (ADR-0065). A Form without one stays open only to its collaborators. Core's Team code rename check does not see Forms' binding, so a renamed code silently drops it. Co-organizers count like the Owner team for permissions; Team code bindings, the Certificate template chain and the public "Düzenleyen" line still read the one Owner team (ADR-0092).
_Avoid_: event type as a separate identity source, a second Owner team on an Event, a fake GENEL team, ownerGroup as something other than a Group; reviving EventType for certificate templates; URLs or query names that say eventType; Forms deciding team leadership itself; a Leader reading a Form's responses

**Co-organizer** (Ortak düzenleyen):
A Team or a person who manages one Event with the same rights as its Owner team (ADR-0092). The Event keeps one Owner team; the list is core's data on the Event, never a Keycloak group or role. A Co-organizer team is kept by Team code and carries two choices, both set by whoever adds it: management (`leaders`: only its Leaders, ancestors' Leaders included, and plain membership gives no right on the Event, certificate roles, Team door scan and `team_competition_manage` included; `members`: its members too, under the same rules as the Owner team's members; by default the Owner team's rule) and visibility (`co_organizer`: shown on the site, the Ticket page and certificate verification as "Ortak düzenleyen"; `helper`: a Helper team). A Co-organizer person is kept by account, counts as a Leader of that Event, has no choices, is never shown publicly, and loses the right 30 days after the Event ends. At most 10 teams and 10 people; Privileged roots cannot be added. Only the Owner team's Leaders and Privileged people change the Owner team, the list and its choices, delete or archive the Event, and assign Door staff. Every change is a Team audit record row; Co-organizers carried onto a copy are written as additions from source `copy`. Adding and removing are mailed to the person or the team's Leaders; a choice change or an expiry is not. Every member of a `members` team sees the Event's attendees and their personal data, as the Owner team's members do (ADR-0092 addendum 2026-11-25).
_Avoid_: a second Owner team; making it a Keycloak role or group; letting Co-organizers change the list; showing Co-organizer people publicly; printing Co-organizers on the certificate PDF; choosing `members` for a large team without meaning every member to see attendee data

**Helper team** (Yardımcı ekip):
A Co-organizer team whose visibility is `helper`: it manages the Event like any Co-organizer team, but is shown only in the admin panel, never on the site, the Ticket page or PDF, certificate verification, public Event JSON, the public team filter or mail variables (ADR-0092). Its Certificate templates cannot be bound to the Event; when a team becomes a Helper team or leaves the list, a binding to its template is removed in the same write (ADR-0092 addendum 2026-11-25).
_Avoid_: reading it as fewer rights (rights come from the management choice, not the visibility); showing it on any public surface, a certificate design included

**Attendance rule** (Sertifika kuralı):
Per-Event certificate eligibility, edited in the panel's certificate rule editor (`/v1/events/:id/certificate-rule`): `none` (no certificates), `once` (at least one Check-in on a Counted Oturum), or `count` ("at least M of the N Counted Oturum"). Under `once` and `count` every Required Oturum must also have a Check-in. N is the live Counted Oturum: on an unarchived EventDay, not archived, not cancelled. M is a whole number the organizer sets, shown with its percentage ("at least 6 of 8 (75%)"); left empty it is ⌈3N/4⌉, the 75% default chosen on 2026-11-23, which reverses ADR-0026's rejection of a 0.75 default (ADR-0026 addendum 2026-11-24). The default is a per-Event starting value, not a club-wide lock. The effective threshold is min(M, N), so a cancellation never makes the rule impossible. N = 0 issues no certificate, `once` included. ARTLAB 2026 example: eight Oturum, all counted, at least six Check-ins. `ratio` (Check-ins / N ≥ a decimal) is a legacy kind: Events that have it are judged as before, new writes refuse it, and the panel offers to turn it into `count`. See ADR-0026, ADR-0027.
_Avoid_: counting EventDays; treating `once` as one EventDay; a club-wide threshold every Event must use; a decimal ratio for new rules; EventType-keyed rule; the retracted EventDay=oturum lock; counting cancelled or uncounted Oturum in the denominator; issuing a certificate on an Event with zero Counted Oturum; measuring time attended (there is no check-out)

**Counted Oturum** (Sayılan oturum):
An Oturum whose "counts" flag is on, so its Check-ins count toward the Attendance rule and it is part of N. Existing Oturum count; a new `NETWORKING` Oturum does not count by default. A Check-in on an uncounted Oturum stays in the ledger but is not counted. Set in the certificate rule editor, not in the Oturum form.
_Avoid_: deleting or cancelling an Oturum only to keep it out of the count; calling it a "session" (that is a Sign-in session)

**Required Oturum** (Zorunlu oturum):
A Counted Oturum every eligible person must have checked in to, whatever the threshold: someone who reaches M but missed a Required Oturum gets no certificate. Always counted (a database CHECK). A Required Oturum that is cancelled or archived drops out of the requirement.
_Avoid_: a Required Oturum that does not count; failing people for a Required Oturum that was cancelled

**Certificate**:
A credential for one person, of one of two kinds: participation in one Event, or an Award in a Result publication (award certificate, ADR-0068). It is an immutable issued record, a human public-verification page, and a PDF containing a verification QR. The public verification page also shows the attendance snapshot taken at issuance: Counted Oturum attended, N, and the programme time of those Oturum ("6 of 8 Oturum · 9 hours"); never on the PDF, absent on certificates issued before the snapshot existed, and shown as it is on a revoked or below-threshold manual one. This public line was chosen knowing it is personal data (ADR-0040 addendum 2026-11-24). The canonical QR target is the stable `skyl.app/c/{serial}` Short link; core redirects it to the human page at `yildizskylab.com/sertifika/{serial}`. Check-ins update eligibility but do not issue it; automatic issuance begins only after Attendance finalization, while an authorized operator may issue one manually. An issued Certificate pins its Certificate template version and remains unchanged when the template changes. Award certificates go to the Tickets of the Entrant that won the Award; template resolution checks Award and Competition bindings before the Event. When a published result is corrected, affected award certificates are revoked and issued again.
_Avoid_: treating eligibility as issuance; issuing immediately after a Check-in; regenerating an existing Certificate when its template changes; reprinting a participation Certificate as a "winner" certificate; putting email, User id, Ticket id, Oturum titles, Check-in times or a manual issue's justification on public verification; printing attendance on the PDF; an EventType table for templates; Typeform lists as the source of truth

**Attendance finalization**:
The declaration that an Event's Check-in ledger is complete and automatic Certificate issuance may begin: the eligible people are snapshotted and one durable issuance job each is queued. It happens once per Event, either by Auto-finalize or by an organizer. An organizer may finalize once a Published Event has ended or its last live Oturum has ended, without waiting for Auto-finalize (ADR-0039 addendum 2026-11-24); a Draft or Cancelled Event cannot be finalized. Who finalized is recorded, or that it was automatic. People who become eligible afterwards are reached with a Rescan.
_Avoid_: issuing on the first eligible Check-in; using `active=false` as certificate finalization; finalizing before the last live Oturum ended; asking organizers to make an Event inactive before finalizing

**Auto-finalize** (Otomatik kapanış):
Attendance finalization done by core one hour after the last live Oturum ends (counted or not; an Oturum without an end time uses its EventDay's, then the Event's end), for a Published, unarchived Event whose Attendance rule is not `none`. It is not silent: the panel shows when it will happen, marks it "automatic" afterwards, and the person who published the Event gets a short mail with how many certificates were queued (`core.certificate-auto-finalized`). A per-Event switch in the panel turns it off; it is on by default and was off for Events that had ended unfinalized when the feature shipped, so old Events send no bulk mail. It does not run for an Event more than seven days past due. It runs by itself so that organizers need not press anything; this reverses the earlier rule against finalizing from the clock (ADR-0039 addendum 2026-11-24).
_Avoid_: finalizing old Events in bulk; a second finalization when an organizer and Auto-finalize race; mailing the attendees anything beyond their certificate mail

**Rescan** (Uygunları yeniden tara):
After Attendance finalization, queues a certificate for every Ticket that is eligible now, has never had a Certificate for the Event (active or revoked), and has no pending job; for example after a Check-in was corrected. Allowed only on a finalized Event, by whoever may issue certificates. A revoked Certificate is not issued again by a Rescan; that takes a manual issue. Finding nobody opens no batch.
_Avoid_: reissuing revoked certificates; a rescan before finalization; treating it as a second finalization

**Manual issue justification** (Elle verme gerekçesi):
The reason an organizer writes when issuing a Certificate manually to a Ticket below the Attendance rule (1–500 characters). Required below the threshold, optional otherwise; no second approval. It is kept on the issuance batch with who and when, and is visible only in the panel to those who may read the Event's certificate workspace, never on public verification.
_Avoid_: an approval step for below-threshold issues; showing the justification publicly

**Certificate template**:
An editable certificate design identity whose published version is selected for future issuance. Resolution order is Event binding, then Owner-team binding, then the required SKY LAB default. Co-organizer teams are not in that chain; a `co_organizer` Co-organizer team's template may be bound to the Event explicitly, a Helper team's may not (ADR-0092). An Event template belongs to one Event, is bound only to it, is created from the Event, and is copied with the Event (ADR-0038 addendum 2026-11-25).
_Avoid_: EventType template; hard-coded HTML as the hidden default; resolving fallback separately in each caller; binding an Event template to a team or the club; listing Event templates among team templates

**Certificate template version**:
An immutable published snapshot of a Certificate template, including its layout and assets. Existing Certificates keep their pinned version; editing creates a draft that must be published as a new version.
_Avoid_: mutating a published version; changing historical PDFs when a template is edited; silently publishing an external-design sync

**Event template**:
A Certificate template that belongs to one Event (`event_id`), at most one live per Event. Its owner team is the Event's Owner team and follows it when that changes; on an Event without an Owner team it is club-wide and, like the Event, Privileged-only. It starts as a copy of the published layout the Event uses at that moment (`from: current`), or from a chosen template or a blank layout, is bound only to its own Event (`template_event_scoped`), and is bound automatically when it is published; a draft is never used. Anyone with Update on the Event may create, edit and publish it and bind the Event instead to a published template of the Owner team, a Co-organizer team (ADR-0092) or the club, seen only as a short summary. Copying the Event makes an independent copy of it. See ADR-0038 addendum 2026-11-25.
_Avoid_: binding it to a team, the club or another Event; listing it among team templates; tying its permission to team template rights; sharing one Event template between a copied Event and its source

**Background placement**:
How a Certificate template's background (image or PDF) sits on the page: `backgroundPlacement {fit, x, y, scale}`, where `fit` is `contain`, `cover`, `fill`, `none` (CSS `object-fit` meaning), `fitWidth` or `fitHeight`, `x`/`y` are `object-position` fractions (0–1, 0.5 = centre) and `scale` multiplies the fit's scale. Image render, PDF render and the editor use the same box. A layout without it renders exactly as before. Uploading a background whose ratio differs from the page fits the page to it, with undo (ADR-0038 addendum 2026-11-25).
_Avoid_: separate geometry in the image path, the PDF path and the editor; changing how an old layout without the field prints

**Background text conversion**:
Turning selected text of a PDF background into editable layers: the chosen text is removed from the PDF and placed as layers in the same spot and style with the nearest font, and the original PDF is kept so "Orijinale dön" restores it. Only on request, only the selected text, one page; scanned, outlined, invisible (OCR) and vertical text does not convert. It is a narrow, deliberate exception to not cloning external editors (ADR-0038 addendum 2026-11-25).
_Avoid_: converting the whole PDF; converting shapes or images; dropping the original; silently swapping a missing font without telling the editor

**Certificate font**:
A font a team or the club uploads for certificates (`certificate_fonts`), stored as a sanitized WOFF2. Uploading needs certificate template rights for that team, a Leader or a Certificate manager with the template-management role (club-wide: Privileged); anyone who may edit a template may use the template's team's and the club's fonts. A font used by a layout is copied into the published version, so archiving it never changes a published version or an issued Certificate. Variable fonts, collections and fonts that forbid embedding are refused; a font missing Turkish letters is accepted with a warning (ADR-0038 addendum 2026-11-25).
_Avoid_: using a font from another team; storing or serving the raw upload; core parsing fonts itself; letting an Event editor without template rights upload one

**Certificate manager**:
A Member of one of the Event's organizer teams who holds one or more team-bound certificate-management roles in addition to the access Privileged people and that team's Leaders already have. The role comes from a Role group membership, not a per-user grant (ADR-0076). It does not extend outside the Event's organizer teams (the Owner team and the Co-organizer teams) that person belongs to, and membership of a Co-organizer team whose management choice is `leaders` gives none (ADR-0092); an Event without an Owner team remains Privileged-only.
_Avoid_: a realm role that represents a team; a per-user certificate role; a grant that unlocks every team's certificates; making every team Member a manager by default

**Public listing**:
A Group attribute (`public_listing=true`). Visitors may see that team and its members. Unset means hidden (SKYSEC, YK, ADMIN). Managed on the Group in Keycloak / superadmin, not an app allowlist.
_Avoid_: hiding a team only in CMS, a second privacy table

**Public leaders**:
A Group attribute (`public_leaders=true`). Visitors may see Leaders only. Use when the roster stays private but coordinators are public. `public_listing` already implies leaders are visible.
_Avoid_: a second Group tree for "visible SKYSEC"

**News**:
A published item of the CMS (inscribed) `news` collection, of one of two kinds, news (haber) or announcement (duyuru); every feature works for both kinds (ADR-0067). Club announcements in the new world live here. Only its published state lives in the CMS; it is written, versioned, approved, scheduled and linked to Events, Seasons, Forms and Teams in core, and only the News publisher writes it to the CMS (ADR-0099). A Team's News is written by its Leaders and the Leaders of the Teams above it, and also by its members when the Team's "Haber yazabilenler" setting is "Tüm üyeler" (then through Leader review); club News and any Team's News by holders of `news:manage` (ADMIN, YK); YK approves (News approval); DK reads only. The byline is the owner Team's display name, or SKY LAB; a person's name stays in core's audit record. The body is the HTML subset core writes, sanitized when written and wherever it is read. An item may carry a publish date, an end date, a featured end date, a cover with alt text, a gallery, attachments, links, a call-to-action link, an Event, a Season, a Form link, related Teams, Publishing surfaces, and an audience: everyone, Members only, or named teams with their sub-teams. Core writes it to the CMS only when its time comes and archives it at its end date, so readers do not filter by date. The audience is a real access boundary enforced by the CMS on every read path; a public read never returns a restricted item, and the site and SkyApp read with the signed-in person's token instead of filtering themselves. Restricted items are not written until that rule and the leak tests pass; until then (step one) the audience field holds only "everyone" and every item is public.
_Avoid_: Announcement as a core-API entity, `/api/announcements` on super-skylab; writing News directly in inscribed (by any person, the site's editor drawer or SkyApp); a workflow state in the item's data; a draft written to the CMS and hidden by the reader; enforcing approval only in the panel; audience as a display hint filtered by the reader; a writer that sends back only the fields it knows (the update replaces the whole item)

**News version** (Haber sürümü):
An immutable snapshot of a News item in core: its text, images, files, links, Publishing surfaces, times and e-mail request (ADR-0099). Every submission, decision and publication leaves one; autosave overwrites only the open draft. Editing a live item makes a new version while the live one stays published until the new one is approved, unless the change is a Restrictive change. Restoring an old version makes a new draft that goes to News approval again. Only an approved version reaches the CMS; the CMS keeps no history of its own.
_Avoid_: editing the live version in place; a restored version going live without approval; keeping version history in the CMS

**News approval** (Haber onayı):
YK's decision on a submitted News version: approve it, with its Publishing surfaces, its e-mail request and featuring; return it with a note; or reject it with a reason (ADR-0099). Holders of `news:approve` (ADMIN, YK) decide, and any member of the group may; YK may narrow the surfaces and the e-mail request, never widen them. A YK member may approve their own version, and the record says so ("kendi onayı"). Nobody bypasses it. A submission undecided for 7 days falls back to draft. It is not Mail onayı: the News mail it approves is not submitted again in SkyNotify.
_Avoid_: a named person or a delegate as approver; Privileged people skipping approval; approval checked only by the client; widening surfaces at approval; calling it Mail onayı

**Leader review** (Lider ön onayı):
In a Team whose "Haber yazabilenler" setting (`team_news_member_authoring`) is "Tüm üyeler", the step a member's News version passes before News approval: the Team's Leaders, or the Leaders of a Team above it, forward it to YK, return it, or reject it (ADR-0099, ADR-0065 addendum 2026-12-02). A Leader's own version goes straight to YK. The setting is "Liderler ve koordinatörler" by default and when it cannot be read; the Team's managers and Privileged change it.
_Avoid_: a member's version reaching YK without Leader review; a setting on a parent Team applying to its sub-teams; treating Leader review as approval

**News publisher** (Haber yayıncısı):
Core's single identity that writes News to the CMS: a separate Keycloak client that gets its token with its own credentials and carries only the CMS content write right (ADR-0099). The `news` collection's create and write rule accepts only its `azp`, on every write path. Core writes one way, from an outbox in the same transaction as the transition, with the full item and the CMS version check, and retries on failure; a nightly consistency check compares both sides, and core's state wins. In the CMS the item's `UpdatedBy` is the publisher; the real author and approver stay in core.
_Avoid_: core's general service account as publisher; using its secret for anything else; a person's token writing News; the CMS's copy overriding core's

**Publishing surface** (Yayın yüzeyi):
A place a News item may appear: the main site, a Team's or an Event's site, SkyApp (ADR-0099). Kept on the item (`surfaces`), and each reader filters by its own key. An author targets their own Team's sites, the main site and SkyApp; YK and ADMIN any surface. One News approval covers every surface; YK may narrow, never widen.
_Avoid_: a separate copy of the item per site; a surface reached without approval; a reader choosing items by owner Team instead of surface

**Featured** (Öne çıkarma):
A News item shown in the main site's showcase until an end date (ADR-0099). Only YK sets it, at approval; at most five at a time; core turns it off at the end date. Ending it early is a Restrictive change.
_Avoid_: featuring without an end date; an author or Leader featuring their own item

**Restrictive change** (Kısıtlayan değişiklik):
A change to a published News item that only reduces its visibility: unpublishing, removing a Publishing surface, bringing the end date forward, ending featuring, removing an image or attachment, withdrawing an e-mail request not yet sent (ADR-0099). It needs no approval; the author, the owner Team's Leaders, YK and ADMIN make it, and it is recorded in the audit. Core classifies the change itself; any other change widens and goes to News approval.
_Avoid_: the client declaring a change restrictive; requiring approval to take an item down

**News send** (Haber gönderimi):
Mailing one published News item through SkyNotify. Usually it is part of a News version: the author adds an e-mail request (audience, format, subject) and YK approves it together with the web (News approval); once the version is published in the CMS, core hands the send to SkyNotify, which reads the item from the CMS, checks that it is the expected version, and sends it without Mail onayı, recording that core approved it and who did (ADR-0099). Those with SkyNotify's direct send permission may also send a published item to a new audience from SkyNotify's send screen. It stores a snapshot of the item; later edits change only the web. Core resolves the audience: Members of the chosen teams and their sub-teams plus their Team followers, cut down to the item's audience, minus people whose Communication preference is off, disabled or unverified accounts, and accounts without an address; a Leader asks only for their own tree. Mail goes only to the Primary e-mail. Every mail carries a one-click opt-out for its own category. Opens and clicks are recorded per person as for every mail (Tracked send, ADR-0074).
_Avoid_: SkyNotify resolving the audience from its own Keycloak group lookup; e-mailing automatically on publish; core handing the send over before the version is published in the CMS; submitting News mail for Mail onayı a second time; sending a restricted item to a Team follower

**Form respondents audience** (Form yanıtlayanları kitlesi):
The people of one Form, as Forms gathers them and hands them to SkyNotify as a short-lived source for a bulk send (ADR-0087, replacing ADR-0075 decision 6 and the core-side parts of its 2026-11-08 addendum). Forms checks the sender with its own rule (a collaborator of the Form, or the Forms-wide admin role), gathers the non-archived respondents (an account's Primary e-mail from core, a guest's address from the response; invalid and repeated addresses are counted and dropped) and posts them to SkyNotify (`POST /v1/form_mail_sources`, valid 30 minutes); SkyNotify sends from that source. A send the sender declares to be only about the recipient's own application (`islem`) goes to every respondent; any other send is `duyuru`, and SkyNotify asks core's Communication preference checkpoint for every recipient as for every bulk send (ADR-0072); a non-Member, with or without an account, gets it only with an active Contact consent and promotional content only with the Promotional consent, which SkyNotify's consent gate applies (ADR-0075 decision 6, kept by ADR-0087). The sender sees the recipients, opens and clicks of their own send one by one (ADR-0074 addendum 2026-11-24). Filters by response status or workflow step, and an Owner team Leader path, would be Forms' rule in that source.
_Avoid_: core resolving a Form's respondents or standing between Forms and SkyNotify for them (ADR-0087); core deciding by itself who may read a Form; a Leader reading a Form's responses; mailing a respondent an announcement without passing core's preference checkpoint; mailing a non-Member respondent an announcement without Contact consent, whether or not they have an account

**Communication preference** (İletişim tercihi):
A Member's choice of which optional Notifications to receive on which Channel (ADR-0067, ADR-0070). A category is a source, club-wide or one team, times a kind, news or announcement (and, per Team, "Ekip çalışması" for Team workspace Notifications, on by default for the Team's members; ADR-0096), plus one master switch; each row also names its Channel, and each Channel has its own master switch. The settings screen shows each category only with the Channels that make sense for it, not a full category × Channel grid. Club-wide and the Member's own teams are on by default (ADR-0062); following another team is off by default. A setting on a parent team covers its sub-teams, and the most specific setting wins. Teams are kept by Keycloak group id, so renaming or moving a team keeps the choice. Kept in core (`communication_preferences`), edited in Account center or through the signed one-click link in each mail, which turns off only that mail's category on that Channel. Required Notifications (login codes, account security, tickets, certificates, Mail onayı) ignore it, and so does the Inbox: an Inbox item is written whatever the preference says. Every mail on the `duyuru` Message stream asks core when it is queued and again on every dispatch turn just before it is sent, whatever SkyNotify screen it came from (list, Keycloak group, form respondents, approved send): the person's own off for that category (or the team above it), the Channel's master switch or an inactive account stops it; a default alone does not stop a mail whose recipients the sender chose, or a mail to a Form respondent, whose audience Forms hands SkyNotify (ADR-0072, ADR-0087). Account erasure deletes it.
_Avoid_: Announcement preference (the old name, from before it carried a Channel); treating it as Contact consent; one club-wide switch only; storing it in Keycloak attributes or SkyNotify; copying it into SkyNotify's Suppressions; an opt-out link that silences every category or every Channel; letting the preference hide Inbox items

**Team follow** (Ekip takibi):
A Member's own choice to receive the News mail of a visible team they are not in. Off by default. A follower receives only items open to everyone or to all Members, never team-restricted items.
_Avoid_: making a follower a team member; following hidden teams

**App preference** (Uygulama tercihi):
One small per-person setting of one app, such as whether Forms' "Formlarım" list shows details (ADR-0081). Kept only in core (`app_preferences`): the person's Keycloak `sub` × the app's namespace × a key → an opaque JSON value with a `schemaVersion`; core stores, limits (4 KB a value, 32 keys and 32 KB per app) and deletes it, but never reads what is inside. The app gives the default, and only the person's explicit choice is stored. An app reaches only its own namespace, picked by the token's `azp` through core's client map (`APP_PREFERENCE_CLIENTS`); `azp` is a namespace selector here, never a substitute for the `core` audience, and a service account's token is refused. Account center sees each app's key count and last change and can reset an app, never the values. Only view state is written: open or closed, sort, density, columns; never a name, an e-mail, form content or search text. Browser storage is only a cache. Account erasure deletes it.
_Avoid_: storing it in Keycloak attributes or in the app's own database; core interpreting or validating the value; one app reading another's namespace; putting language, theme or time zone here (they are cross-app and get schema fields of their own); writing drafts or other temporary work into it

**Site client**:
The Keycloak OAuth client of one public site (for example `frontend-main` for the main club site, `frontend-arge` for arge, `frontend-artlab`, `frontend-yildizjam` and `frontend-skydays` for event sites) and that site's Site tenant: its content is stored under the client's id (`azp`). CMS rights are client roles on that client (`content:read`, `content:write`, `schema:sync`; people get them through `cms:access`), not a global CMS master key; the site's own server-side account only reads. Full scope is off, so a token for one site never carries another site's roles. One site, one client; it is made by the Keycloak configuration scripts, and its secret goes from Keycloak straight into the secret store.
_Avoid_: one `cms:access` on `skycms` that unlocks every site; a site's server-side account that can write content; Full scope on a Site client; a localhost redirect on a production Site client; one client shared by several sites; handing a client secret to a developer or putting it in a build

**Site tenant**:
One public site's content space in the CMS (inscribed), keyed by its Site client's id. Every site that is edited in the CMS, event sites included, is its own tenant on the one live CMS; adding a site adds a Site client, a tenant registration with anonymous reads of published content, a CORS origin and the site's own deployment, but no backend code. Published content is read at run time without a token; editing uses the editor's own token for that site. Collections are not per tenant: they are shared by every site, so event sites start with page blocks only.
_Avoid_: a new CMS backend, fork or reborn cms-backend per site; reading the CMS with a secret at build time; treating a collection key as private to one site

**Site editor**:
A User who may edit one site in the CMS, that is, who holds `cms:access` on that Site client through a Group. For an event site the rule is: Privileged Groups, plus the Leader groups of the lab team that owns the site (its Owner team), plus the Leader groups of the event's organization team (`/UYELER/ORGANIZASYON/<EVENT>`): ARTLAB → AIRLAB and ORGANIZASYON/ARTLAB, YıldızJam → GAMELAB and ORGANIZASYON/YILDIZJAM, SkyDays → SKYSEC and ORGANIZASYON/SKYDAYS. For the main site and arge the groups are listed in ADR-0056. The existing Group tree carries it; there is no separate editor group. The admin panel's list of sites a person can edit is a hint for the UI, not the authorization; the CMS decides. SkyApp edits the main site's Teams with the same rule (it no longer writes News: only the News publisher does, ADR-0099): `frontend-main`'s `cms:access` (and `client:admin`) include SkyApp's own CMS roles, so the main site's grant is the only one, and the app writes the shared collections with the person's own token (ADR-0056, SkyApp addendum).
_Avoid_: a `site-editorleri` (per-site editor) group tree; granting an event site to every Leader group or to every member of its organization team; granting `cms:access` to a single person; turning on Full scope to learn which sites a person edits; a SkyApp tenant, a server that writes for SkyApp, or granting SkyApp's CMS roles to a Group

**cms:access**:
A client role on a Site client meaning this User is a CMS editor of that site: it bundles `content:read` and `content:write`, and the site shows its editor only to holders of it. It is granted only to Groups (Privileged and the Leader groups of top teams, `/UYELER/<area>/<team>`; which ones per site is in ADR-0056, and for an event site the Site editor rule), never to single people or to a Sub-team's Leader group (ADR-0065 addendum of 2026-10-12). Write access is site-wide, so it covers every page of that site but no other site; which Teams items a Leader may change still follows Group membership.
_Avoid_: treating cms:access as superuser of all content; treating it as retired by the inscribed cutover (ADR-0056); granting it to a single person, to all members, to a Sub-team's Leader group, or as a default role

**client:admin**:
A client role on a Site client for CMS tenant administration: creating a team and fixing any team's Teams item, for example after its Leader leaves or for a Sub-team (whose Leaders are no Site editors). It can also change that site's CMS tenant settings, so only the `ADMIN` and `YK` roots hold it, never DK, which reads and does not write. It is an admin role: a group that holds it is a Protected group.
_Avoid_: giving it to Leaders or to DK; treating it as the editor role (that is `cms:access`)

**Product hostname**:
The subdomain of `yildizskylab.com` a product is served on, with `sandbox-<name>.` for its sandbox (ADR-0090). Product names are short English words for the product's job: `admin.`, `my.`, `forms.`, `notify.` (the SkyNotify UI), `mail.` (SkyMail, the club mailbox, once the old name is deleted; ADR-0100), `status.` (the status page; the server jobs' heartbeat is its `/heartbeat` path), `events.` (SkyEvents). Event and club names are proper nouns and stay as they are (`gecekodu.`, `artlab.`, `skydays.`, `yildizjam.`, `ekstrem.`, `arge.`, `agc.`). A renamed product has one address: the old name is deleted at the cutover, not kept as a redirect. `bildirim.` and `duyuru.` are Microsoft 365 sender subdomains, not product hostnames.
_Avoid_: Turkish product hostnames (`iletisim.`, `durum.`, `nabiz.`); `mail.` for the SkyNotify UI; keeping an old hostname as a redirect

### Team workspace

**Team workspace** (Ekip çalışma alanı):
A Team's internal working place in the Panel, open to every member of the Team, not only its Leaders (ADR-0096): Team meetings, Team tasks, Idea boards, Learning paths and resources, Team notices, and the Team's report. Kept in core under the Team's Keycloak group id, not its Team code. Every record has a scope: the whole Team or chosen sub-teams (squads are sub-teams, not a new entity); a scope is managed by its Team manager and by ADMIN and YK, read by its members, its managers and Privileged readers. A member sees only their own attendance, submissions and progress. The member's Panel menu is "İşlerim" (today's meeting and code field, open tasks, open polls, notices) and "Ekibim". Its optional Notifications are one Communication preference kind per Team, "Ekip çalışması". Opens with `TEAM_WORKSPACE` (`off` / `pilot` / `on`) and needs `TEAM_DELEGATION`.
_Avoid_: running it on Event, Oturum, Ticket or Check-in; keying records by Team code; a separate product or hostname for members; showing one member another member's attendance or submissions; a leaderboard of members

**Team meeting** (Ekip toplantısı):
A Team's internal meeting, one-off or born from a Meeting series, tied to the Season that covers its start (ADR-0096). Not an Event: it has no Ticket, door, certificate, guest or public page, and never appears on the site, a calendar or the door. Its attendance is a Meeting attendance row per expected person, not a Check-in.
_Avoid_: Event, Oturum, internal Event, unlisted Event; counting it toward an Attendance rule (Sertifika kuralı); showing it on any public surface

**Meeting series** (Toplantı serisi):
A weekly rule (day, time, length, place or online link, scope) that opens Team meetings ahead, in Europe/Istanbul time, until its end or the active Season's end. A single date can be cancelled or moved; changing the series changes only future meetings.
_Avoid_: rewriting past meetings when the series changes; ICS or calendar sync (not in scope)

**Attendance status** (Yoklama durumu):
A person's mark at one Team meeting: Var, Geç, Mazeretli or Yok, unweighted. Written by the person with the Attendance code (Geç after the Team's grace minutes, default 10) or set by whoever manages the meeting, each change kept with writer, old and new value. At close the expected people (the scope's members at that moment, Leader groups included) are frozen: unmarked becomes Yok, an Absence notice becomes Mazeretli unless the Team setting turns that off. Someone who joins later is not expected at past meetings; someone who leaves keeps their row. No time in or out is measured.
_Avoid_: Raporlu (the old word; it is Mazeretli); weights per status; counting a later joiner as Yok; deleting a row

**Attendance code** (Yoklama kodu):
The 6-digit code, with a QR carrying the same code, shown on the meeting screen and changing every 30 seconds; the previous code is accepted 30 seconds more. Derived from the meeting's secret and the time, not stored. Open from 15 minutes before the start until the manager closes it or 2 hours after the end; only a current member of the meeting's scope can use it, with limited wrong tries. The member types it into one field on "İşlerim" without choosing the meeting.
_Avoid_: Oturum QR; Ticket QR; a static code for the whole meeting

**Absence notice** (Mazeret bildirimi):
A member's "Katılamayacağım" before a Team meeting, with an optional short note; it makes the row Mazeretli at close. No reason field; the note is deleted 30 days after the meeting.
_Avoid_: a reason category or document upload; keeping the note

**Attendance rate** (Devam oranı):
(Var + Geç) / (Var + Geç + Yok) over a person's, a scope's or a Team's meetings; Mazeretli is left out of the denominator and Geç is also counted on its own.
_Avoid_: counting Mazeretli as absent; weighting Geç

**Meeting minutes** (Toplantı tutanağı):
A Team meeting's agenda, notes, decisions and action items; attendees come from the attendance. Published to the scope's members. An action item becomes a Team task in one step. PDF is the browser's print, not rendered on the server.
_Avoid_: a separate attendee list typed by hand; server-side PDF

**Team task** (Görev):
Work given to a Team, sub-teams or people, with a deadline, a submission kind (file, link, short text, or only "Tamamladım"), an optional submission close and an optional score (ADR-0096). Publishing opens a Task assignment for every person in scope, and for anyone who joins the scope before the deadline.
_Avoid_: one shared done state for everyone (Planner style); a Form per task; score penalties or rubrics

**Task assignment** (Görev ataması):
One person's state on one Team task: Atandı, Teslim edildi, Düzeltme istendi, Kabul edildi or Muaf. Geç and Eksik are not stored; they are computed from the deadline including the person's extra time. Extra time is per person, and "extra time for those who have not submitted" is given in bulk, never as a copy of the task. Reviewed (accept or ask for changes, with a comment) by whoever manages the task's scope.
_Avoid_: storing Geç or Eksik; copying a task to extend it; one person's submission completing another's

**Task submission** (Teslim):
A version a person hands in for a Task assignment; handing in again adds a version and keeps the old one. A file is private Media of its own purpose (`team_submission`: encrypted, scanned, no permanent address; core gives a short-lived link per open and records it). Whoever cannot see the task cannot see the file. Files are deleted 1 year after the task's Season ends (ADR-0062).
_Avoid_: a public or permanent file link; overwriting the previous version

**Idea board** (Fikir panosu):
A Team poll where ideas are added (by members unless the Leader turns it off) and each gets Destek, Nötr or Karşı, changeable while open. Ranked by weights (default 10 / 2 / −5, per board) with the counts always shown; results live or after close. Votes are secret: nobody, the Leader included, sees who voted what; the person sees only their own vote. Per-person votes are deleted 30 days after close, counts stay. At close a decision text is written and the chosen idea may become a Team task. Single- and multiple-choice polls are kinds of the same entity.
_Avoid_: open votes; a block vote; ranking without the counts

**Learning path** (Öğrenme yolu):
A Team's courses and modules. A module is completed by the person's "Tamamladım" or when its linked Team task is accepted; no prerequisites or locked order. A resource (a link, a private Team file, or a short note) can be attached to a module.
_Avoid_: prerequisites; video hosting

**Team notice** (Ekip notu):
A short, pinnable note in the Team workspace, without approval and without comments, visible only to the Team. Not News and not Team mail: a notice that must go by e-mail is Team mail (YK approves).
_Avoid_: calling it duyuru; mailing it; showing it outside the Team

**Team status update** (Ekip durumu):
The Leader's fortnightly Yolunda / Riskli / Yolunda değil with a short note. When missing, "güncelleme yok" shows and the Leader is reminded.
_Avoid_: a computed health score in its place

**Risk signal** (Uyarı):
A rule core computes per Team and shows with its reason: no meeting for 21 days; the last 4 weeks' Attendance rate under 60 % or 15 points below the 4 weeks before; on-time submission under 50 %; no Leader or the Leader's Membership term ended; no Team status update for 30 days.
_Avoid_: one composite health score; hiding the reason

**Active member** (Aktif üye):
Someone in the Team now who in the last 28 days was Var or Geç at a Team meeting, submitted a task, voted, or completed a module.
_Avoid_: counting Team membership alone

**Club overview** (Kulüp panosu):
The page in "Kulüp yönetimi" where ADMIN, YK and DK see every Team: members and Active members, meetings in the Season, Attendance rate and its trend, on-time submission, last meeting, Team status update and Risk signals; comparison and trend charts, a Team × week heat map, area and Season filters, CSV; drill-down to a Team and a member. YK and ADMIN manage the Team they open, DK only reads. A Leader sees their own Team's report and compares it only with the unnamed club average, never other Teams' names or numbers.
_Avoid_: showing Leaders a named Team comparison; area Leaders getting new rights from it

### Event operations

**Ticket**:
A person's door identity for one Event. Member apply writes a REGISTERED Ticket; Guest apply and Walk-in write a GUEST Ticket. A GUEST Ticket whose address an account holds verified is a Linked guest Ticket: still GUEST, owned by that account (ADR-0094). Capacity and the door read this row, not a forms response. A Ticket is `active`, `waitlisted` (on the Waitlist) or `cancelled` ([ADR-0109](docs/adr/0109-a-ticket-has-a-status-a-full-event-has-a-waiting-list-that-moves-by-itself-and-holders-are-reminded-the-evening-before.md)); only an active one is a door identity, and only active ones count for Capacity, attendance, certificates, Competitions and Event mail (except the waiting-list and cancellation notices, and an organizer's message, which may also go to the Waitlist). It is never deleted to cancel it. Ticket QR is the door proof, distinct from SkyPass QR (membership) and Event QR (join poster).
_Avoid_: treating a skyforms response as the door identity; treating Ticket as the Event poster QR; treating Ticket as only an email row; reading every Ticket that is not cancelled as valid (a waitlisted one is not); a second Ticket for a person who registers again (their cancelled one is reopened)

**Capacity** (Kontenjan):
How many active Tickets an Event takes; `0` is no bound ([ADR-0109](docs/adr/0109-a-ticket-has-a-status-a-full-event-has-a-waiting-list-that-moves-by-itself-and-holders-are-reminded-the-evening-before.md)). Once full, a person's own registration and an accepted Forms response go on the Waitlist, or write no Ticket while the Event's Waitlist is off. An organizer adding one person from the panel goes past it, and the panel warns; an attendee import does so only when the organizer asks for it, else its rows follow the same rule. A Walk-in on a full Event is refused. Lowering it takes nobody's Ticket away.
_Avoid_: counting Forms responses, waitlisted or cancelled Tickets; a Capacity per Oturum; taking Tickets back when it is lowered

**Waitlist** (Bekleme listesi):
The people waiting for a place on a full Event, each a `waitlisted` Ticket, in the order they joined ([ADR-0109](docs/adr/0109-a-ticket-has-a-status-a-full-event-has-a-waiting-list-that-moves-by-itself-and-holders-are-reminded-the-evening-before.md)). On by default, an organizer may turn it off per Event. When a place frees, the longest waiting person's Ticket becomes active by itself and they are told; an organizer may also move someone up by hand, past the Capacity if needed. It moves only while the Event is Published and has not started; afterwards it stays as it is. A person may leave it until the Event ends.
_Avoid_: letting a waitlisted Ticket through the door; a timed offer the person must accept; putting a Walk-in on it; a separate record beside the Ticket

**Ticket cancellation** (Bilet iptali):
A Ticket's change to `cancelled`, by its holder until the Event starts (a Member from their account, a Guest from the Ticket page) or by anyone who may edit the Event until it ends ([ADR-0109](docs/adr/0109-a-ticket-has-a-status-a-full-event-has-a-waiting-list-that-moves-by-itself-and-holders-are-reminded-the-evening-before.md)). The place goes to the Waitlist. The holder is always mailed about their own cancellation, and about an organizer's only when the organizer asks. An organizer may restore the Ticket, which gets a new link and QR. A Ticket with a Check-in, or one that is a current Entrant, cannot be cancelled. A response rejected in Forms cancels nothing: it marks the Ticket for the organizer to decide.
_Avoid_: deleting the Ticket; confusing it with cancelling the Event (Event status); a Forms rejection cancelling a Ticket by itself; an accepted response reopening a Ticket its holder or an organizer cancelled

**Event reminder** (Etkinlik hatırlatması):
The one Notification to every holder of an active Ticket at 18:00 Istanbul time the day before the Event starts ([ADR-0109](docs/adr/0109-a-ticket-has-a-status-a-full-event-has-a-waiting-list-that-moves-by-itself-and-holders-are-reminded-the-evening-before.md)). It is transactional: its e-mail cannot be turned off, its push can. An Event of several days has one, before its first day; a new start day earns a new one.
_Avoid_: calling it an announcement; a reminder per Oturum; confusing it with the Feedback invite's reminder; an unsubscribe link in it

**Form slot**:
A named form attachment on an Event (apply, contest, …). One Event may have several. A slot is an external URL or a Skyforms Event form; the public attach handle is a Short link (`formUrl` on the Event). A Form sits in one current Event's slots only, a Draft's or an ended Event's too: naming it on a second is `409 form_in_use`, which says which Event holds it when the caller may see that Event (ADR-0069, 2026-11-22). A Form two Events named before that rule stays on both; nothing is moved or deleted. An accepted response to a slot's Form writes a Ticket to each current Event that names it (one, except a Form shared before the rule), unless that Event is Cancelled, ended, or had closed applying when the response was sent (Registration closure). Only an accepted response writes a Ticket, and only while the Event's "Otomatik bilet gönder" setting is on (the default); with it off, and for responses given before the Form was bound, the person is an Unticketed respondent until an organizer sends the Ticket (ADR-0069 addendum 2026-11-25). A Feedback form is not a Form slot and writes no Ticket (ADR-0069).
_Avoid_: a single unnamed formUrl as the only product model forever; Typeform as a slot; parsing a Form id out of the URL string; dumping a logged-in User onto this link; attaching a feedback form as an extra slot; reusing last year's Form on this year's Event (make a new Form from it in Skyforms); ticketing an ended Event from its Form

**Unticketed respondent** (Biletsiz yanıtlayan):
A person who gave a not-rejected response to the Form in one of an Event's Form slots and holds no Ticket for that Event (ADR-0069 addendum 2026-11-25). The panel shows them in the Katılımcılar tab as "Bilet gönderilmedi", or "Forms'ta onay bekliyor" while Forms has not accepted the response. They come from the responses given before the Form was bound (collected when it is bound) and from responses accepted while the Event's "Otomatik bilet gönder" setting is off. Right after binding the panel asks whether to send all of them Tickets; otherwise an organizer sends Tickets one by one, to a selection, or to all, through the usual Ticket rules (one per person, capacity and waitlist). A pending response cannot be sent a Ticket. Core keeps only the response id and time, the Forms status, the account id, or a guest's name and e-mail; the record is deleted when the Ticket is written, when the response is rejected or archived in Forms, when the Form is unbound, on Account erasure, and two years after the Event ends.
_Avoid_: counting it as a Ticket or letting it into capacity, the door, attendance, certificates or Ticket mail; storing the response's answers; confusing it with the Form respondents audience (Forms' bulk mail source); writing a Ticket for it without an organizer's action

**Feedback form** (Geri bildirim formu):
A Form bound to an Event, or optionally to one Oturum, to ask attendees what they thought (ADR-0069). It is its own field, not a Form slot: its responses write no Ticket, and core answers Forms with 2xx either way. One Form sits in one place only: an Event's apply or extra slot, an Event's Feedback form, or an Oturum's Feedback form; anything else is 409. The Event manages its Form link like an apply Form's. It is mailed to the Ticket holders with a Check-in (guests included): the Event's to those with a Check-in on any of its Oturum, an Oturum's to those with a Check-in on it, 2 hours after the target ends unless the organizer turns that off or sends now. Anyone with the link may answer; answers stay tied to the person. An Event copy does not copy it; a new Form is made from the old one instead.
_Avoid_: a feedback form writing Tickets; mailing it to every Ticket holder rather than the checked-in; calling feedback anonymous; copying a Feedback form onto an Event copy

**Feedback mode** (Geri bildirim kipi):
How an Event asks about its Oturum (ADR-0069): `event` (default; one Event Feedback form), `per_session` (each Oturum may have its own Feedback form, mailed to its checked-in attendees; the Event's stays optional) or `event_with_sessions` (one Event Feedback form that asks about each Oturum inside it, built in Forms). Outside `per_session` the Oturum forms are kept but not mailed. A person gets at most one feedback mail a day, listing that EventDay's forms. An Event copy copies the mode, not the forms.
_Avoid_: a mail per Oturum; storing in core how the Form asks about the Oturum; deleting Oturum forms when the mode changes

**Feedback invite** (Geri bildirim daveti):
The row core keeps for each Ticket and target (Event or Oturum) it mailed a Feedback form to, with a random personal code (ADR-0069). The mail links straight to the Form with the code, never through a Short link. A Forms response marks the invite answered by its code, else by the logged-in User; a guest is matched by the code only. Unanswered invites get one reminder 3 days later with the same link; closing the Form, cancelling the target or removing the form cancels it for good. The row goes 90 days after the first mail, leaving counts.
_Avoid_: a personal code in a Short link; hashing the code so the reminder cannot resend it; a second reminder; reminding after the Form closed

**Event form**:
A skyforms Form bound to an Event. Creating one bounces the operator into skyforms (Gecekodu draft as a Group extra, when it exists) and returns to the same Event page. Forms stay skyforms; this is not a second forms product.
_Avoid_: embedding the skyforms editor in superadmin; inventing a new forms app; treating a component-group clone as the whole Form; Typeform; Google Forms

**Skyforms draft template**:
A skyforms form draft bound to a Group as a reusable starting point (for example Gecekodu). There is no live Gecekodu template form today; drafts are the path.
_Avoid_: one shared live form that every Event mutates; inventing a template that does not exist yet

**Member apply**:
A logged-in User registering for an Event with their Keycloak account. That writes the Ticket. They are not sent to a public Form slot. Identity (name, email) comes from the User. Event-specific questions are Apply extras on that Ticket, collected in-product, not by dumping the Member onto Guest apply. Apply-for-other is the admin exception that writes another User's REGISTERED Ticket.
_Avoid_: redirecting a signed-in User to skyforms as the only apply path; forcing Members through Guest apply; treating Keycloak profile as the only place for plate/university/t-shirt

**Guest apply**:
A person without an account, or who will not create one, registering through a public Form slot (skyforms or an external URL). Operators may also Guest apply from the Event hub (name, email, phone) so a guest Ticket exists before Desk check-in.
_Avoid_: forcing every attendee through a public form; treating Guest apply as the logged-in path; a second guest identity besides the guest Ticket email; using Guest apply to enroll a Member

**Linked guest Ticket** (Bağlı misafir bileti):
A GUEST Ticket core linked to the one account that holds its address verified (ADR-0044's addresses: verified Primary, YTÜ-linked School, proven Personal e-mail), ADR-0094. It keeps the guest's name, e-mail, phone, code and QR, so the door still finds it by the guest's e-mail and name, and by the person too; the person sees it under their own Tickets and may cancel it. It is linked when written (the account holds no Ticket on the Event), after the user sync's pass, or by the one-time command, all behind one switch. Nothing is merged: when the account already holds a Ticket on the Event the guest Ticket stays unlinked and works as before. An ownerless Certificate is linked the same way, by its Ticket's owner or its address. Account erasure clears a linked Ticket's guest name, e-mail and phone. No account is ever made for an address.
_Avoid_: "claim" as something the person does (core links it, nobody claims it); linking by an unverified address or one two accounts hold; turning the Ticket into a REGISTERED one; merging two Tickets of one person on one Event; making an account for a guest's address

**Apply-for-other**:
A Privileged or Owner-team Leader Member apply on behalf of another User from admin, writing that person's REGISTERED Ticket. The attendee is not sent to a public Form slot. Walk-in Event QR is not this.
_Avoid_: Guest apply for a Member; dumping the Member onto skyforms; treating this as the attendee's own `/applications/me`; Walk-in; inventing a second Ticket type

**Desk check-in**:
Operator yoklama in superadmin: pick a person or guest email, or type the Ticket code, resolve the Ticket, mark Check-in on an Oturum. Surfaces: `/qr` and the Event hub roster/session. Success copy is name · session · time. Same Check-in row as the Staff scanner; the camera stays sky-app.
_Avoid_: UUID as the primary label; treating superadmin as the Staff scanner camera; EventDay grain; staff scanning the Event poster

**Apply extra**:
A per-Event question beyond Keycloak identity (licence plate, university, t-shirt size, …). The Event defines the schema once. Member apply answers it in-product; Guest apply answers the same schema on the Form slot after locked name/email. Answers live on the Ticket. The door still reads the Ticket, not the extra, unless a later product says otherwise.
_Avoid_: storing plate on the User as a global profile field; a second identity besides the Ticket; skyforms as the only store of extras; a different extra schema for Members vs Guests on the same Event; stuffing extras into a contest Form slot

**Walk-in** (Kapıda kayıt):
A person with no Ticket registered at the door by Door staff (anyone who may write the Event's door): name and e-mail, optionally phone, university, department and grade (ADR-0093). If the person already holds a Ticket for the Event (a guest's by the e-mail, a Member's by their account e-mail) no second one is written and the door says so. Otherwise a GUEST Ticket is written, even for a Member's e-mail, under the capacity: a full Event refuses it, never its waiting list. The ticket mail goes, as for any new Ticket: the person needs the Ticket for the Oturum QR and the certificate. In the `venue` Entry mode the day's Venue entry is written in the same request (source `walk_in`). Each one is a Team audit row. Scanning the Oturum QR without a Ticket is not Walk-in: it writes nothing and shows how to register. Staff still do not scan the Event QR poster at the door; a person's own join from the poster is not built.
_Avoid_: staff scanning Event QR; treating Walk-in as a second door credential beside SkyPass QR and Ticket QR; Walk-up as a second term; an Oturum QR scan writing a Ticket; a Walk-in writing a Ticket into a Member's account; putting a Walk-in on the waiting list; giving Door staff `ticket.assign` for it

**Competition** (Yarışma):
A contest inside one Event, with its own rules, Stages and result (ADR-0068). The Event's Owner team, Season, registration (Tickets), authorization and certificates are the Competition's too; ownership is not stored again. An Event may hold several Competitions. Code-judged contests run on an outside platform (for example Codeforces Gym) and their results are imported; SKY LAB runs no code judge. Large CTFs stay on SKY-SEC's CTFd and are imported; small ones run here. A Competition never moves to another Event; it can be copied into one, with its Stages and settings but without Entrants or results, by someone who may manage Competitions in both Events (ADR-0066, 2026-10-19).
_Avoid_: Competitor (the old one-row-per-person model with an `isWinner` flag); treating the Event's `ranked` field as a Competition; running untrusted code in core or on the platform server

**Stage** (Aşama):
A time-boxed part of a Competition with exactly one Scoring strategy and its settings. Invisible in a single-stage Competition.
_Avoid_: treating a Stage as an EventDay or an Oturum

**Entrant** (Yarışmacı):
One row in the standings: a person or a team. Its members are Tickets of the Event, REGISTERED or GUEST; signing up goes through the Event's own apply paths. A person is in at most one Entrant per Competition.
_Avoid_: Competitor; a separate identity store for teams; a Competition-only application form

**Scoring strategy** (Puanlama stratejisi):
A pure function that computes score, tie-break keys and display detail for a Stage from its ledger: `manual`, `problems`, `rubric`, `ctf` or `metric`. The ledger (submissions, verdicts, judge scores, imported results, corrections) is append-only; a correction reverses a row with a reason and writes a new one, and standings can be rebuilt from it at any time. Scores are fixed-point integers. Equal scores share a rank (1, 1, 3). A new kind of scoring is a new strategy in code.
_Avoid_: separate tables and endpoints per contest type; runtime plugins or a formula language; floating-point scores; editing or deleting a ledger row

**Leaderboard** (Puan tablosu):
The standings as shown to one viewer: hidden, live, frozen, or entrants-only. A freeze is applied on the server: public reads ignore every row after the freeze time, while organizers see the live table.
_Avoid_: freezing only in the client; treating the Leaderboard as the result

**Result publication** (Sonuç ilanı):
An organizer's explicit act that publishes a Competition's result as an immutable, versioned snapshot: rank, score, Award and the display name at that moment. A correction is a new version with a reason; the public sees the latest. Passing the end time or the Event ending is not a Result publication.
_Avoid_: deriving results from the clock or from `active=false`; silently editing a published result

**Award** (Derece):
A title given to an Entrant in a Result publication (first place, honourable mention, "best design"). An award certificate is issued for it.
_Avoid_: an `isWinner` flag

**Series** (Seri):
A table that totals the published results of several Competitions under one rule, ranked per period: the year (Season) or a named date range inside the Series (AGC's term). A Competition falls into a period by its Event's start date.
_Avoid_: EventType; an implicit total per Owner team; counting unpublished results; treating a period as a second Season

**Competition staff** (Yarışma görevlisi):
People assigned to one Competition, optionally. Organizers are the Leaders of the Event's organizer teams, that is the Owner team and the Co-organizer teams (and of the teams above them), Co-organizer people, holders of `competition:manage` and Privileged people; Team membership alone manages no Competition unless the Team setting `team_competition_manage` is on for the team the person's level comes from; it is never read from a Co-organizer team whose management choice is `leaders` (ADR-0068 addendum, ADR-0092). Staff manage their Competition like organizers, publishing results included, except opening a new Competition, assigning staff, archiving or restoring it and Series settings (accepted on 2026-10-12, not built yet). Nobody scores their own Entrant, organizers and Privileged people included (core #336, not live yet). A Judge (jüri üyesi) is assigned to a Competition, Stage or category, sees only what is assigned to them, and does not see others' scores before publication.
_Avoid_: making every Owner-team Member a manager; deriving judges from team membership; reading the retired Team setting on competitors (`members_manage_competitors`) as any right; letting a plain member add someone else as a competitor; reading the right to edit the Event as a right to add others as competitors

**SkyNotify**:
The club's communication service and its console (ADR-0070, ADR-0091), called SkyMail until 2026-11-24. What people see is "Notify", written the way Forms' name is written next to it ("Forms" → "Notify", "SKY LAB Forms" → "SKY LAB Notify"; ADR-0091 addendum 2026-12-01); the technical names stay `skynotify`. It delivers every Notification on every Channel and is where Mail templates, mailing lists, Mail onayı and Suppressions live; its console is served at `notify.`. All its names moved to `skynotify` in one cutover on 2026-11-26 (ADR-0091): repositories `skynotify-backend` and `skynotify-frontend`, the Keycloak client `skynotify` and its `skynotify:*` roles, `SKYNOTIFY_*` settings, images, the database.
_Avoid_: calling it SkyMail (that is now the club mailbox); İletişim as the product's name; renaming technical names to `notify`; keeping both the old and the new technical name side by side after the cutover

**SkyMail**:
The club's shared mailbox product on `mail.yildizskylab.com` (ADR-0091, ADR-0100): every Club address and the shared Club mailbox `info@`, read and written only through this product's own Microsoft 365 registration. It has its own Keycloak client `skymail` (roles `skymail:use` and `skymail:manage` for YK, `skymail:read` for DK), repositories `skymail-backend` and `skymail-frontend`, and database in the shared Postgres. Whoever holds an active Club address sees "Benim postalarım" (mail to and from that address), whatever their roles; all of YK runs the Team inbox and the addresses; DK reads everything and writes nothing (ADR-0077), and each of its opens is audited. It deletes no message. Until 2026-11-24 "SkyMail" was the name of SkyNotify: older ADRs that say SkyMail or `skymail` mean SkyNotify.
_Avoid_: calling SkyNotify SkyMail; sending bulk mail from SkyMail (that is SkyNotify's); reading `info@` with SkyNotify's registration (ADR-0073 decision 1); Exchange's `conversationId` or folder queries as the product's threads or views

**Club address** (Kulüp adresi):
A person's `ad.soyad@yildizskylab.com` address, an alias of the Club mailbox, not a mailbox or account of its own (ADR-0100). Turkish letters become ASCII; the club's role addresses (`info`, `postmaster`, `abuse`, `noreply`, `yk`, `dk` and the like) are never given to a person. YK gives one to any Member, usually a YK member, at most one active address each (ADR-0100 addendum 2026-12-03); SkyMail keeps which address belongs to which `sub`, with membership read from core and changes learnt from core's events (an hourly check as the safety net), and the alias itself is added or removed in Exchange by SkyMail's Exchange worker, from a command on RabbitMQ that carries no address (the worker reads it from SkyMail with its own service account; ADR-0104); the exchange plan and YK's confirmation by hand remain the fallback. States: pending (assigned, not yet in Exchange), active, released (the person left the club, their account was erased, or YK released it: the alias stays, nobody else gets it for 12 months, mail to it is Unowned, the same person may take it back unless the account was erased), available, removed. Leaving YK does not release it: SkyMail asks YK whether to release it, and it stays active until YK decides. Closing the person's sign-in does not touch it. While active it is also the person's Club e-mail on their account, which signs in. It is never a School, a Personal or a Primary e-mail (ADR-0044) and never receives account mail or Notifications. Mail goes out from it through Graph with `from` written explicitly, and every send is checked against the sent copy.
_Avoid_: a mailbox or licence per member; storing it in Keycloak other than as the Club e-mail while active; giving a released address to someone else within 12 months; forwarding it to the person's own mailbox; giving it to a User who is not a Member; putting the address in a message on RabbitMQ; giving the Exchange worker a role that writes any recipient but `info@`

**Club mailbox** (Kulüp kutusu):
The one Exchange mailbox `info@yildizskylab.com` that holds every Club address's mail and `info@`'s own (ADR-0100). Kept for good; SkyMail never deletes a message ("trash" only hides it from a view), and its size is watched. Only YK opens it in Outlook, where every message is visible: the split into views is SkyMail's, not the mailbox's.
_Avoid_: treating the per-person views as a privacy boundary inside the mailbox; deleting mail from it through SkyMail

**Team inbox** ("info@ / Sahipsiz"):
SkyMail's shared view of mail to `info@` and of Unowned messages, run by all of YK (`skymail:manage`) and read by DK (ADR-0100). Read, star, archive and trash are one state for the whole team; a message can be assigned to one or more active Club addresses, after which it also shows in their "Benim postalarım"; replies go out as `info@` by default. Every assignment, send as `info@` and trash is in SkyMail's audit log.
_Avoid_: per-person read state in the Team inbox; a single owner per message there

**Unowned message** (Sahipsiz ileti):
A message in the Club mailbox that SkyMail cannot tie to an active Club address: one that came by Bcc (Exchange keeps the alias in no header), one to a released or available address, or one no rule matched (ADR-0100). It goes to the Team inbox with a hint (came by Bcc, released address). When a person's account is erased, their messages become Unowned.
_Avoid_: guessing an owner from the display name or the subject; dropping it

**Notification** (Bildirim):
One "what happened, to whom" request a service such as core sends to the communication service (SkyNotify, ADR-0070): a Notification type, its recipients by Keycloak `sub`, the variables, and an `Idempotency-Key`. The sender says what and to whom; SkyNotify picks the Channels, the time and the wording. For optional types the sender also passes the Channels each person allows, from their Communication preference.
_Avoid_: the sender choosing the Channel; a Notification addressed by e-mail address when the person is known; using `/v1/mail_tasks/single` for new notifications, except to a recipient without an account

**Notification type** (Bildirim türü):
The stable key of a kind of Notification (`event.cancelled`), the widening of the Template key: its category, whether it is required (ignores the Communication preference), its default Channels, its lane (system mail never waits behind bulk sends), and one content variant per Channel. The e-mail variant is a Mail template; the Inbox, push and SMS variants are short plain-text templates.
_Avoid_: a separate template per Channel with its own key; renaming a key in place

**Channel** (Kanal):
One way a Notification reaches a person: `email`, `inbox` (in-app), `push` or `sms`. Each has its own sender and error rules inside SkyNotify. Web push and WhatsApp are not Channels.
_Avoid_: medium; transport; treating the Inbox as a kind of push

**Delivery** (Teslim):
One send of one Notification to one person on one Channel; the widening of today's SkyNotify queue row (`mail_queue`, which keeps its name and gains `channel` and `recipient_sub`). It carries the tries, the lease and the result.
_Avoid_: one row for all Channels of a person; message (for the row)

**Message stream** (Gönderim akışı):
The kind of a mail, which picks its mailbox and its rules (ADR-0072). `islem` (transactional) is the `hesap@` and `bilgi@` mailboxes on `bildirim.yildizskylab.com`: login codes, verification, Mail onayı, certificates, tickets, and the Forms mails a respondent's own answer triggers (received, accepted, rejected, returned, reopened), which Forms sends to SkyNotify itself from its own outbox (ADR-0087). `duyuru` (broadcast) is the announcement mailbox on its own subdomain, `skylab@duyuru.yildizskylab.com` (ADR-0072 decision 10; the mailbox's earlier address `duyuru@bildirim.yildizskylab.com` stays an alias). The stream follows the send's purpose, not its queue priority. A `duyuru` mail carries a Communication preference category, obeys the preference and the Suppressions, and carries the one-click unsubscribe headers and a visible unsubscribe link; an `islem` mail carries no category, ignores the preference and the unsubscribe record, and carries neither the headers nor the link, while a bounce Suppression applies to it as to every stream. Tracking does not follow the stream: every mail is tracked. Lists and Keycloak groups are always `duyuru`, and so is a form owner's bulk send to a form's respondents (the Form respondents audience, sent from SkyNotify) and a send to named people, unless the sender declares that the mail is only about the recipient's own application. An operator's mail goes to the address on the list and uses no Contact point. There is no commercial stream: a mail whose main purpose is promotion leaves on `duyuru` and goes only to people with the promotional consent (ADR-0072 addendum 2026-10-24).
_Avoid_: deriving the stream from the queue priority; unsubscribe headers on transactional mail; calling a form owner's general announcement to respondents transactional; "Forms mail is transactional" without saying which mail; promotional content to anyone without the promotional consent; treating a short sponsor thank-you or logo in an informative announcement as promotional

**Suppression** (Bastırma):
An address-level "do not send" record in SkyNotify, with a reason (ADR-0072). A permanent failure (bounce: one delivery status notification, read from SkyNotify's own sender mailboxes, or one relay refusal, saying the address does not exist; ADR-0073) stops mail on every Message stream except account mail, which is sent and flagged. A soft failure or a delay is recorded and never suppresses, and a bounce never expires by itself. An unsubscribe (`unsubscribed`) stops only the `duyuru` stream; it is kept in its own table, never as a column of the bounce list, so an older SkyNotify image never stops transactional mail because of it, and it is written only through SkyNotify's own signed one-click link, which a mail to an address core does not know carries, or, once Yahoo's Complaint Feedback Loop is set up, by a complaint report matched to that mail. A Suppression is not a Communication preference: it has no category, team or default, and core's opt-outs are never copied into it. When the address later belongs to an account, both apply and the stricter wins. The recipient lifts their own unsubscribe from the same link's page; an operator may lift it only when the person asks or after a mistake, with a separate role (`skynotify:unsubscribes:reactivate`), a warning on the confirmation screen and a required reason, and the audit trail keeps who, when and why, never the address. A bounce is removed with `skynotify:suppressions:manage`. Account erasure deletes the person's Suppressions (ADR-0051, decision 4 as narrowed).
_Avoid_: treating a Suppression as a Communication preference; suppressing after a soft failure or a delay; parsing a plain-text bounce or a report's subject; letting an unsubscribe stop transactional mail; lifting a recipient's unsubscribe without their request, a reason or the separate role; keeping a Suppression, or a hash of the address, after erasure

**Tracked send** (Takip edilen gönderim):
A SkyNotify send whose opens and clicks are recorded per person (ADR-0074). Every recipient gets a random token: a 1×1 pixel and links rewritten through SkyNotify at SMTP time; the stored body stays clean. Panel sends are tracked under `SKYNOTIFY_TRACKING_OPERATOR`, with no box and no way for the sender to turn it off; services' mails (login codes, verification, Forms' confirmations, notifications) under `SKYNOTIFY_TRACKING_SYSTEM`; both flags start off. A mail that carries a code or a one-time link gets only the pixel; elsewhere only links that are the same for every recipient are rewritten, never one built from a variable of a service mail or from the recipient, nor one the sender marked "do not count". Every recipient is tracked, including addresses without a Keycloak account, non-Members and people who objected (ADR-0074 addendum 2026-11-24). Per-person events become anonymous after 90 days; totals stay for good when at least 10 recipients were tracked, otherwise they go with the content after a year.
_Avoid_: rewriting a reset, verification, login or invitation link; a per-mail "stop tracking" line; storing the IP or raw user-agent; calling an open "read"

**Open event** (Açılma olayı):
One load of a Tracked send's pixel or one click of its rewritten link, stored with time, the link for a click, a client class and whether it was Likely automated. Never stores the IP, raw user-agent, Referer or location. A weak signal: some clients load images without the person, some never load them. `skynotify:mails:read` reads it per person and also sees every mail's content and recipients with nothing masked, login codes and one-time links included; there is no separate tracking read role (`skynotify:mails:tracking:read` was removed in SkyNotify on 2026-12-02). The sender sees their own send's recipients, opens and clicks one by one; a system mail has no sender person, so it is read per person only through `skynotify:mails:read` (ADR-0074 addendum 2026-11-24).
_Avoid_: "read receipt"; resending automatically to people with no Open event; judging a Member by it

**Likely automated** (Muhtemelen otomatik):
The mark on an Open event that a machine probably made it: Apple Mail Privacy Protection preloading, a mail provider's proxy, a security scanner, an open or click seconds after delivery, a burst of clicks. Shown, not hidden; the first open that is not Likely automated counts as the first real open.
_Avoid_: dropping the event; treating a proxy open as proof of reading

**Tracking preference** (Takip tercihi):
A Member's objection to Tracked sends, kept in core next to the Communication preference (`scope='tracking'`, `channel='email'`, ADR-0074) but not one of its categories: the master switch does not touch it. The default is that everything is tracked; `opt_in` stays only as an operator emergency brake, not a personal choice (ADR-0074 addendum 2026-11-24). Ticking "Postalarımın açılmasını ve tıklamalarımı izleme" in Account center or objecting in writing does not stop tracking: the person's Open events are kept, the tokens in mail already sent stay open and new mail is tracked (ADR-0074 addendum 2026-11-24). There is no switch in the mail itself.
_Avoid_: treating it as Contact consent or as a Communication preference category; a per-mail switch; reading an unticked box under `opt_in` as explicit consent

**Contact point** (İletişim adresi):
Where a Channel reaches a person: the Primary e-mail for `email`, a Device registration for `push`, a phone the person verified with a code for `sms`. The Inbox needs none; the `sub` is enough. A person without a Contact point for a Channel is skipped on it and counted.
_Avoid_: an admin-typed phone as an SMS address; an e-mail address other than the Primary e-mail

**Device registration** (Cihaz kaydı):
One app install's push token, kept in SkyNotify and written by the app with the person's own token on every launch, removed at sign-out, when the push provider says it is gone, or after 270 days unseen. Account erasure deletes it.
_Avoid_: keeping push tokens in core; a push topic instead of the person's devices

**Inbox item** (Kutu öğesi):
One entry in a person's in-app "Bildirimlerim", written by the `inbox` Channel from the Notification type's Inbox variant: a short title, a summary and an in-app link, not a copy of the ticket, certificate or News it points to. Seen, read and archived are kept on the server and shared by the person's devices. It is written whatever the Communication preference says, but only for types whose default Channels include `inbox`. Only its owner may read or mark it; others are told it does not exist. Kept 90 days, or less when its source ends earlier; Account erasure deletes it.
_Avoid_: notification feed (for the stored row); copying the source record's body into the item; letting the preference drop an Inbox item; keeping Inbox items with no end date

**Mail template**:
A SkyNotify message definition — a subject, an HTML body and a plain-text body — rendered for each recipient with the variables of that send. Archived, never deleted. It is the e-mail variant of the Notification type with the same key (ADR-0070).
_Avoid_: "template" on its own where a Certificate template or a Skyforms draft template could be meant; e-mail theme; treating the React Email file as the template rather than one way of writing it

**System template**:
A Mail template another service sends by its Template key: core's welcome and certificate mail, Keycloak's account mail. It cannot be archived and its key never changes; its wording is edited in SkyNotify like any other Mail template's.
_Avoid_: locked template; read-only template; treating "system" as "not editable in SkyNotify"

**Template key**:
The stable, readable handle a service addresses a Mail template by (`core.welcome`, `keycloak.verify-email`). A System template always has one; its UUID is never the contract. The same key names the Notification type the template is the e-mail variant of.
_Avoid_: a template id as the integration contract; renaming a key in place

**Authoring mode**:
One of the three ways a Mail template's body is written in SkyNotify: JSX (React Email code using the club's mail components), Visual (the block editor) and HTML (raw markup). A Mail template may hold a source in several modes at once.
_Avoid_: editor type; treating a switch of mode as converting or discarding the other sources

**Main source**:
The one source of a Mail template, among its Authoring modes, whose render is what gets sent. Making another source main is a deliberate choice; the other sources are kept, never overwritten by it.
_Avoid_: active mode; primary source (Primary e-mail is another thing); last-saved-wins

**Mail template version**:
A snapshot of a Mail template — its subject, every source and which one is main — written on every change, with who wrote it: an operator or a Template seed. An operator's version is a draft until published; one published version is sent at a time, and any version can be compared with another as rendered mail and restored.
_Avoid_: a save that changes live mail; comparing versions as raw HTML diffs; hard-deleting old versions; treating a Template seed write as outside the history

**Required variable**:
A variable a Mail template must keep referencing because the mail cannot do its job without it: the reset link, the certificate VerifyURL, the ticket QR. The ones the sending service's contract declares are fixed alongside the Template key; an operator may mark further variables required, but cannot release a contract one.
_Avoid_: locked parts or fixed sections; letting an operator remove a service's link from its mail; treating every variable a sender supplies as required

**Mail attachment** (Posta eki):
A file the sender hands to the communication service with one mail, today only the ticket PDF (ADR-0082). Only on a single-recipient transactional mail, only on the e-mail Channel, PDF or PNG, at most two and 2 MiB in all (decoded). The service keeps it only until the mail is sent or fails for good, then deletes it; masking and Account erasure cover it. Bulk sends take none, and the service never fetches a file from core or another domain service.
_Avoid_: attachments on bulk mail; the service fetching the file itself; keeping attachments after sending; calling a Media attachment or a Form slot by this name

**Template seed**:
The run that writes the Mail templates kept in the repo (`emails/`) into SkyNotify by Template key. It is one of two writers beside SkyNotify's own editor, and it updates a template only when no operator has changed it since the last seed; otherwise it refuses unless forced.
_Avoid_: a seed as a one-off migration; a seed silently overwriting an operator's change; expecting an image deploy to change live mail (only a seed does)

**Mail onayı**:
A SkyNotify draft a User without send permission submits; submitting needs read access to what is submitted (the template, and the list when it goes to one). It goes to a mailing list, to a Keycloak group, or to named people, each of whom gets their own send once approved. A Leader's Team mail needs no list read access: the group must be in the tree core says they lead; and a Team mail written in the free announcement frame (`free.basic`) needs no template read access, since the sender wrote all of it (ADR-0067 addendum 2026-11-08). Approvers (the `skynotify:mails:approve` role, separate from sending) get mail in SkyNotify; if they approve, the send goes out as submitted. An approver (who may also decide their own submission) may instead edit it and then either send the edited version directly or return it to the submitter for their approval; every edit is recorded and the submitter is told. A rejection carries a reason and the submitter may edit and resubmit. A submission undecided for 7 days expires and never goes out. Superadmin does not SMTP.
_Avoid_: putting the approval queue in core or admin; submitting what the submitter cannot read; treating `mails:write` 403 as the product; sending from superadmin; treating Forms review as mail approval; an approver's edit going out unrecorded; a stale submission going out weeks later

**Team mail** (Ekip postası):
An announcement a Leader (or coordinator) sends from SkyNotify to their own Team or Sub-teams below it, always through Mail onayı with YK approving (ADR-0067 addendum 2026-11-08). A Sub-team's Leader sends only to their own subtree; several Teams may be picked in one submission, a picked Sub-team of a picked Team is dropped, each remaining Team is its own send, and a person in two picked Teams gets one mail. Core says which Teams the person leads, read from Keycloak's current membership; SkyNotify reads neither Keycloak nor the token for it, and checks it again on submit, resubmit and approval. It opens with its own SkyNotify switch, not with `TEAM_DELEGATION`: it writes nothing to Keycloak. A Leader without `skynotify:access` reaches only Team mail: SkyNotify derives that seat from core's leadership answer, not from a role, and such a Leader writes a free announcement, no template. Recipients are the members of the picked Teams and their Sub-teams, Leader groups included, never Team followers; SkyNotify finds them from the Keycloak group and asks core about each before sending. It is always `duyuru` with the Team's own category (`team:<groupId>:duyuru`); the most specific Communication preference wins. The send form shows the recipient count. Like every sender, the Leader sees the recipients, opens and clicks of their own send one by one (ADR-0074 addendum 2026-11-24).
_Avoid_: giving Leaders SkyNotify's list read role; mapping SkyNotify roles to Sub-team Leader groups for Team mail; SkyNotify deciding leadership itself; tying Team mail to `TEAM_DELEGATION`; mailing Team followers; `islem` or promotional content as Team mail; sending a Leader's mail without approval

**Event mail list**:
A recipient set for one Event's attendees, managed separately from club-wide lists such as all Members (GECEKODU attendees vs AGC attendees).
_Avoid_: one global club list as the only audience; treating Keycloak group membership as the Event attendee list; treating skyforms responses as the only list

**Short link**:
A skyl.app alias for a URL, created in admin or for a Form. Default alias is a readable slug plus year (`gecekodu`, `skydays2026`), numbered (`gecekodu-2`) when taken; aliases that differ only by case count as the same. Its creator may edit it unless it is a Form link. Human identity may use dots (`gecekodu.skydays`); the skyl.app alias alphabet is alphanumeric plus `_` `-`, so dots become hyphens (`gecekodu-skydays`). UUID is not the public identity. Wherever a link is created, a Short link can be created too. The hop is a silent 301; analysis lives in admin.
_Avoid_: opaque UUIDs as the public identity; treating skyl.app as a logged-in SPA (ADR 0020); using a dotted slug as the skyl.app alias itself; an interstitial or hop SSO; two aliases that differ only by case

**Short-link hit**:
A server-side row written on every Short link redirect, with or without a Channel suffix, immediately before the 301: time, IP / `X-Forwarded-For`, UA, Referer, alias, source (UTM tags or the Channel suffix), and `userId` only if that hop already carried a valid core JWT (Bearer and/or a session cookie this host already accepts). A normal public click (WhatsApp, Instagram, Safari) does not send admin or IdP cookies; empty `userId` is expected, not a bug. Fetching a QR image is not a hit; a scan is, and a code printed with `utm_source=qr` counts scans apart from clicks. The full IP is kept, not shortened, and cleared after a year (ADR-0037, ADR-0062).
_Avoid_: redirecting through Keycloak to discover the clicker; hidden iframe or silent SSO; delaying the 301; waffle/login on skyl.app; counting QR GET as a click; treating empty `userId` as something to “fix” with SSO

**Form link**:
The one Short link of a Form, which every collaborator of that Form sees with the same alias, QR code and clicks. It belongs to the Form, not to its creator: form owners and editors rename it in Forms, and while an Event names the Form the Event decides its alias (an event-managed Form link). Only a URL moderator may disable it.
_Avoid_: one personal link per collaborator; renaming a Form link from the generic admin link list; the Form and an Event both renaming one alias

**Retired alias**:
A Short link's previous alias after a rename. It keeps redirecting to the same link and is never given to another link, so printed QR codes survive the rename; every spelling is kept, a case-only rename included.
_Avoid_: freeing an old alias for reuse; a rename that kills printed links; renaming a link to a name nobody chose

**Channel suffix**:
A short path after a Short link (`/ig`, `/wa`, `/li`, `/mail`, `/web`) naming where it was shared; its Short-link hit records it as the source. An unknown suffix still redirects, untagged, so a mistyped printed link keeps working.
_Avoid_: a separate Short link per channel; answering an unknown suffix with 404; `qr` or `c` as a suffix (`/qr` is the QR image, `/c/…` the Certificate address)

**Participant roster**:
The shared superadmin surface that lists an Event's Tickets. Organizers see attendees here, not only inside skyforms responses or a per-microsite admin.
_Avoid_: Forms as the only roster; a separate admin per skydays/yildizjam site as the source of truth

**Team media library**:
Photos already used on Events of this Owner team. Organizers may reuse them on a new Event of the same team. Never another team's photos.
_Avoid_: a global media picker; cross-team reuse

**Media**:
A file that core stores for any SKY LAB product: a profile picture, an Event cover, a CMS image, an Answer file, a large download or a video. Every Media has exactly one Media purpose.
_Avoid_: asset; upload (for the stored file); attachment

**Media purpose**:
The declared reason a Media exists, such as Event cover, profile picture or Answer file. It fixes who may upload, which file types, how large, and whether the Media is public or private; the product that owns the record may narrow these limits but never widen them.
_Avoid_: category; bucket; preset; a Media without a purpose

**Media attachment**:
The link between a Media and the record that uses it, in core or in another product (an Event, a Skyforms response, a CMS page). A Media with no Media attachment is pending and expires; nothing is kept "just in case". One temporary exception: a CMS image is kept without an expiry until the CMS starts attaching its images.
_Avoid_: attachment on its own (a Form slot is also called a form attachment); reference

**Answer file**:
A Media that a person uploads to answer a Skyforms file question: a CV, a transcript, a student certificate, a portfolio, or a large submission such as a game-jam build. Always private: Skyforms decides who may open it, and the opener gets a short-lived link, never a lasting public address. Erased with the person's Account erasure, and six months after its form closes unless the form's owner keeps it longer.
_Avoid_: application document; başvuru belgesi; treating an Answer file as public CDN content; keeping Answer files with no end date

**Direct upload**:
The path for large Media (big downloads and videos): core grants a one-time upload address for one Media purpose, and the browser sends the file straight to storage instead of through core.
_Avoid_: sending large files through core; a direct upload with no Media purpose

**Skyevents**:
A public Event site (`events.yildizskylab.com` / skyevents / skyevent), now planned; its ADR (draft) changes ADR-0034. Existing microsites (`skydays.yildizskylab.com`, `yildizjam.yildizskylab.com`) stay until that phase.
_Avoid_: building this site in the current Event-ops loop; treating a microsite as the shared Participant roster

**Secret reference**:
What a service's environment holds in place of a secret value: a pointer to the secret in OpenBao, resolved by Dokploy at deploy time (ADR-0049). Production and sandbox references resolve only through their own provider, so a production reference copied into a sandbox application fails the deploy.
_Avoid_: pasting a secret value into Dokploy, GitHub or a chat; copying one environment's settings into another; one provider token that reads both production and sandbox

**Data network**:
A private Docker overlay network that holds one environment's data services (Postgres, Redis, OpenBao, Dokploy's own database) and only the applications that use them (ADR-0061). Membership is written in Dokploy (Advanced → Networks), so every deploy rebuilds it. `dokploy-network` keeps only what Traefik must reach; event applications cannot reach the platform's data services.
_Avoid_: putting a data service on `dokploy-network`; adding a network to a service by hand with `docker service update` on a Dokploy-managed service (the next deploy drops it); deleting a network in Dokploy while a service still uses it; one data network shared by production and sandbox

**Version** (Sürüm):
A product's SemVer 2.0 name for one Release: a `vX.Y.Z` git tag on main's commit of the released tree, a GitHub Release of the same name whose notes come from the Conventional Commits titles since the previous tag, and the same tag added to the image main built, never a new build (ADR-0103). MAJOR breaks a contract the product gives others (`/v1` endpoints, published events, settings, a migration the previous version cannot run on), MINOR adds, PATCH fixes. `vX.Y.Z` and `sha-<7>` never move; `vX.Y` and `latest` follow the newest Release; `:sandbox` and `:production` name what runs in SKY LAB's own environments and are not for other installations. A rollback runs the previous Version's digest.
_Avoid_: building the image again for a tag; a tag on a tree main never tested (except a Hotfix); moving or deleting a published tag; calling `:latest` main's build; pointing an outside installation at `:production`

**Release** (Yayın):
Putting main's tree on production (ADR-0089). A `release/production-…` branch holds one commit on top of `production` whose tree equals main's; its PR is squash-merged once `gate` is green, and the production push re-tags main's image of that tree as `:production` instead of building it again. main itself goes to sandbox on every push (`:sandbox`, `sha-<7>`). It runs as an approved pipeline (ADR-0105): the release train (*toplu yayın*; `toplu` in code) in `skylab-infra` checks the gates, waits for a person's approval on the GitHub environment, merges and promotes; the Deploy agent on the server applies it. It ends when the running container's digest matches GHCR's and the Release's Version is tagged (ADR-0103). Until a product moves to the pipeline, and as the emergency fallback afterwards, a person starts it from the Mac with one command (ADR-0089).
_Avoid_: reading what is live from `git log` (production is squashed; compare trees with `git diff`); merging main into production; building the production image again; calling a green run on main a production deploy

**Deploy agent** (Yayın ajanı):
The service on the production server that does the server side of every approved production change (ADR-0105). It pulls the approved GitHub Deployment, checks the approval through GitHub's API, runs its own versioned code (pre-release encrypted dump, migration and lock gates, the Dokploy image field to the digest, deploy, verification, rollback) and writes the result back as the Deployment's status. It opens no inbound port: OpenBao and the Dokploy API stay on the internal network. It also plans and applies platform settings (OpenTofu, Ansible, the products' own reconcilers) and checks drift every night.
_Avoid_: a self-hosted runner on a public repository; approving a pending deployment through the API instead of a person's click; running a script from the repository that is not the agent's released code (except an approved one-off job); planning a pull request from a fork on the server; letting the agent write OpenBao policies

**Hotfix**:
A Release of one fix while main carries unreleased work: a `hotfix/…` branch from `production` with the fix cherry-picked, tested and built on its own because main never had that tree. The next full Release absorbs it (ADR-0089).
_Avoid_: shipping a fix with a tree-equal Release that also ships others' unreleased work without asking them

**Integration event** (Servis olayı):
A fact one service publishes after it happened ("a response was created", "a form closed"), through RabbitMQ, on its own exchange, without knowing who consumes it (ADR-0071). It carries ids and the fields a consumer needs to decide, never e-mail, name, phone, IP or free text; a consumer that needs more reads the publisher's API. Every message is a CloudEvents 1.0 event with a reverse-DNS type (`com.yildizskylab.forms.response.created`) and an absolute source; SKY LAB's own publishers use the structured mode, whose id is the outbox row id, and send it through a transactional outbox; Keycloak's provider keeps its own body and puts the attributes in headers (the AMQP binding's binary mode), and since 2026-12-04 also writes each event to an outbox in Keycloak's own database, in the transaction that made it, and publishes it with publisher confirms; its id is Keycloak's event id. Each publisher carries the AsyncAPI document of what it sends, checked in CI; e-skylab `docs/events` is the index (ADR-0071, 2026-12-04 addendum). Core publishes on `core.events` when a person becomes or stops being a Member or YK, when their Account erasure starts and when it reaches the services (the Erasure command, ADR-0106): membership and account events carry only the person's `sub` and a version, the erasure event only `request_id` and `sub` (ADR-0106), and a consumer that needs more asks core (ADR-0071, 2026-12-04 addendum). The consumer drops repeats by event id. Core is the orchestrator: domain services (Forms, inscribed and later products) publish events and answer commands, do not call one another, and do not call core's domain endpoints, apart from the shared platform services (user read, media, short link, account access gate, the erasure claim check of ADR-0106, and SkyNotify as the shared delivery service) and the two synchronous calls ADR-0071 keeps by design (decisions 13 and 14, 2026-12-07 addendum): the consent write to core as the consent hub, and SkyNotify's audience read at send time. Frontends, BFFs and event apps are core's clients and outside this rule. Every product sends its own transactional mail straight to SkyNotify as a command; core steps in only for a decision from its own records (preference, consent, audience, team), which SkyNotify asks at send time (ADR-0071, 2026-11-24 addendum). SkyNotify's Forms-specific `form_mail_sources` endpoint stays a written exception (ADR-0087).
_Avoid_: calling a request that waits for its result (mail send) an event; the Erasure command is the one request that travels as an event, because core tracks every service's reply event as a saga (ADR-0106); routing a product's own mail through core; core proxying a frontend's reads of another service (a frontend reads the service it needs with the person's own token; core steps in only when it adds a decision from its own records); calling it an Event or Etkinlik (Event is a club happening); putting contact data in the message; a service declaring its own exchanges or queues; moving a service's internal job queue (SkyNotify `mail_queue`) to RabbitMQ; an event type without the `com.yildizskylab.` prefix or a relative `source`; an event without its AsyncAPI document
