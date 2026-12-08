# Go-live checklist — PhotoCleaner 1.1

Doel: Android in productie op Google Play en iOS in de App Store, beide als versie 1.1.
Opgesteld 2026-12-08. Werk de vinkjes bij in deze file (of laat Claude dat doen) zodra een
stap klaar is.

Volgorde: **A** moet eerst (blokkeert alles), daarna lopen **B** (Android) en **C** (iOS)
naast elkaar. iOS duurt langer door de Apple-inschrijving, dus start C1 meteen.

## Wat al klaar is (in de repo)

- [x] Versies opgehoogd: Android `versionName 1.1`, `versionCode 4` (zit in PR 31); iOS `MARKETING_VERSION 1.1`,
      build 1 (iOS is nooit geüpload, dus build 1 kan nog).
- [x] iOS: uitleg voor lokale-netwerktoegang (`NSLocalNetworkUsageDescription`) toegevoegd. iOS
      vraagt daarom bij het koppelen van een NAS; zonder deze tekst is de vraag leeg en kan
      Apple de app afkeuren.
- [x] Play release notes 1.1 (en-US + nl-NL): `store/play/release-notes.md`.
- [x] App Store-teksten (naam, ondertitel, promotietekst, trefwoorden, beschrijving, NL + EN),
      categorie, leeftijd, privacylabel en notities voor Apple's reviewer:
      `store/appstore/listing.md`.
- [x] Play-listing met "Ruimte vrijmaken": zit in PR 31 (`store/play/listing.md`).
- [x] Privacybeleid (EN + NL): `docs/privacy-policy.md`, publiek via GitHub.
- [x] Pro op beide platforms gebouwd; Play-product `pro_lifetime` staat actief (€4,99).
- [x] Play: store-listing, app-content en closed test "Alpha" zijn eerder goedgekeurd.

Geen enkele tekst zegt iets over wat er met een kopie in Google Foto's gebeurt. Dat blijft zo
tot A2 getest is.

## A. Eerst: PR 31 testen en mergen (blokkeert de release)

- [ ] **A1 — Guus: PR 30 en PR 31 op een echte telefoon proberen.** Android: een
      WhatsApp-map kiezen, "Grootste eerst", de kaart "Begin met je grootste bestanden",
      weggooien en terugzetten. iOS (als je al een iPhone-build kunt installeren): album-filter
      en hoe lang "Grootste eerst" laadt op je eigen bibliotheek.
- [ ] **A2 — Guus: Google Foto's-test op Android.** Vraag: verdwijnt de cloudkopie in Google
      Foto's als PhotoCleaner een foto naar de prullenbak van Android verplaatst?
      1. Kies een testfoto waarvan je zeker weet dat er een back-up is (open hem in Google
         Foto's: geen doorgestreept wolkje).
      2. Gooi hem weg in PhotoCleaner, open de prullenbak van PhotoCleaner en kies
         **Meer acties → Alles nu verwijderen**; bevestig de systeemvraag.
      3. Kijk na een paar minuten op een computer op photos.google.com: staat de foto er nog,
         of staat hij in de Prullenbak van Google Foto's?
      4. Zet de foto daarna terug (prullenbak van je galerij-app of van Google Foto's).
      Geef de uitkomst door; Claude zet hem in `STATUS.md` en past pas dan, als het klopt,
      de store-tekst aan.
- [x] **A4 — PR 31 gemerged** op 2026-12-08 (CI groen).
- [ ] **A3 — PR 30 mergen** (iOS-tests + fix: "Leeg" vóór het laden liet items verdwijnen
      zonder ze te verwijderen). Guus gaf akkoord op 2026-12-08; `main` is erin gemerged,
      Claude merget zodra CI groen is. Raakt alleen iOS, dus de Android-build (B5) hoeft er
      niet op te wachten.
- [ ] **A5 — Claude: na de merge** `CHANGELOG.md` afsluiten als `[1.1.0] — <datum>`, een git-tag
      `v1.1.0` voorstellen en `STATUS.md` bijwerken.

Dependency-updates: PR 12 en 28 zijn op 2026-12-08 gemerged; PR 20 en 21 worden apart
afgehandeld. Wat vóór B5 op `main` staat, zit in de release, dus B7 (testtelefoon) is ook de
controle van die updates.

## B. Android: productie op Google Play

Voorwaarden (Guus, in Play Console):
- [ ] **B1 — Organisatie-accountverificatie** afgerond (stond nog open). Zonder verificatie
      kun je niet naar productie.
- [ ] **B2 — DSA-handelaarsstatus**: Beleid → App-content → als **handelaar** opgeven. Naam,
      adres, e-mail en telefoon worden dan publiek op de store-pagina. Verplicht voor de EU.
- [ ] **B3 — Closed test 1.0 (3)**: controleer of release 3 (1.0) is goedgekeurd (sinds
      2026-12-01 in review). Niet nodig voor productie, wel een goed teken.
- [ ] **B4 — Promotiecode voor de reviewer** (promotie "Play review access") is geldig tot
      2027-05-19; niets te doen tenzij de review later valt.

Bouwen (Guus, in je eigen Terminal, na A4):
- [ ] **B5 — Getekende bundle 1.1 (4) bouwen**, in één regel:
      `cd /Users/guus/Claude/Projects/photo-cleaner && git switch main && git pull --ff-only && cd android && export JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home && ./gradlew --stop && ./gradlew :app:lintRelease :app:bundleRelease`
      Resultaat: `android/app/build/outputs/bundle/release/app-release.aab` (alleen getekend als
      `android/keystore.properties` bestaat). Claude kan dit ook via Remote Control op je Mac
      doen als je dat wilt.

Uploaden en live zetten (Guus, in Play Console):
- [ ] **B6 — Eerst naar closed test "Alpha"**: Testen en releasen → Gesloten testen → Alpha →
      Nieuwe release → `app-release.aab` uploaden, release notes uit
      `store/play/release-notes.md` plakken (en-US en nl-NL) → Opslaan → Indienen.
- [ ] **B7 — Op een testtelefoon** de update via de Play Store installeren en kort nalopen:
      openen, foto-toegang, een dag opruimen, prullenbak, Pro-sheet toont de prijs.
- [ ] **B8 — Productie**: Testen en releasen → Productie → Release maken → "Release uit
      bibliotheek toevoegen" → 4 (1.1) → zelfde release notes → landen: dezelfde 178 als de
      closed test.
- [ ] **B9 — Gefaseerde uitrol**: kies **20 %** bij het uitrollen. Deze app verwijdert foto's;
      een gefaseerde uitrol beperkt de schade van een onverwachte fout. Na een paar dagen
      zonder crashes (Play Console → Kwaliteit → Android vitals) naar 100 %.
- [ ] **B10 — Indienen voor review** in het publicatieoverzicht. De eerste productiereview kan
      voor nieuwe organisatieaccounts enkele dagen duren. Zet "Beheerd publiceren" aan als je
      zelf het moment van livegaan wilt kiezen.

Optioneel, mag na livegang:
- [ ] nl-NL-vertaling van de listing toevoegen (`store/play/listing.md`, `screenshots/nl/`).
- [ ] Nieuwe screenshots met "Ruimte vrijmaken" (Claude kan ze maken op de emulator).

## C. iOS: App Store

Account (Guus):
- [ ] **C1 — Apple Developer Program**: inschrijven op developer.apple.com/programs
      (US$ 99 per jaar). Keuze:
      - **Als persoon**: binnen een dag of twee klaar; de verkopersnaam in de store is je eigen
        naam.
      - **Als organisatie** (zoals op Play): vereist een D-U-N-S-nummer voor de organisatie;
        aanvragen en verificatie kosten vaak één tot twee weken; de organisatienaam staat in
        de store.
- [ ] **C2 — Overeenkomsten, belastingen en bankgegevens**: in App Store Connect de **Paid Apps
      Agreement** tekenen en bank- en belastinggegevens invullen. Zonder dit levert StoreKit
      geen producten en werkt de Pro-aankoop niet.
- [ ] **C3 — DSA-handelaarsstatus** in App Store Connect (Business → handelaarsstatus): als
      handelaar opgeven, anders verschijnt de app niet in de EU.

App aanmaken (Guus, App Store Connect; teksten uit `store/appstore/listing.md`):
- [ ] **C4 — Nieuwe app**: Apps → + → Nieuwe app: iOS, naam `PhotoCleaner`, primaire taal
      Nederlands, bundle ID `com.guus.photocleaner`, SKU `photocleaner-ios`. Advies: houd deze
      bundle ID (gelijk aan Android); `docs/APPSTORE.md` noemde nog een eigen domein, maar dat
      levert niets op en is na registratie niet meer te wijzigen.
- [ ] **C5 — In-app aankoop** `pro_lifetime`: Non-Consumable, €4,99, Delen met gezin aan,
      weergavenaam en beschrijving NL + EN, review-screenshot van de Pro-sheet.
- [ ] **C6 — App-informatie en privacy**: categorie Foto en video, leeftijd 4+, privacybeleid-
      en support-URL, privacylabel **Geen gegevens verzameld**.

Bouwen en testen (Guus in Xcode, of Claude via Remote Control op je Mac):
- [ ] **C7 — Signing**: target PhotoCleaner → Signing & Capabilities → je Team kiezen.
- [ ] **C8 — Archiveren en uploaden**: Any iOS Device → Product → Archive → Distribute App →
      App Store Connect → Upload. Exportvraag: de app gebruikt alleen standaardversleuteling
      (de SMB-bibliotheek en HTTPS van Apple), en `ITSAppUsesNonExemptEncryption = NO` staat al
      in het project.
- [ ] **C9 — TestFlight**: build op je eigen iPhone installeren, Pro kopen met een
      sandbox-account (Gebruikers en toegang → Sandbox), "Aankopen herstellen" proberen, en een
      dag opruimen inclusief "Onlangs verwijderd".
- [ ] **C10 — Screenshots** (6,9 inch, 1320 × 2868, NL + EN): Claude maakt ze op de simulator met
      dezelfde stockfoto's als Play zodra je dat vraagt.

Indienen (Guus):
- [ ] **C11 — Versie 1.1**: teksten plakken, screenshots uploaden, build kiezen, de in-app
      aankoop koppelen ("In-app aankopen en abonnementen"), review-notities plakken, kiezen
      voor **handmatig vrijgeven** of **automatisch na goedkeuring**.
- [ ] **C12 — Indienen voor review** (meestal 1 tot 3 dagen). Overweeg **gefaseerde release**
      (7 dagen) om dezelfde reden als B9.

## Na livegang

- [ ] Claude: `STATUS.md` en `CHANGELOG.md` bijwerken met de datum van livegang per platform.
- [ ] Guus: na een week Android vitals en de App Store-crashes bekijken; pas dan nieuwe
      features.
- [ ] Ieder jaar vóór 31 augustus: `targetSdk` naar het niveau dat Play eist.
