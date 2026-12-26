# Deploy av Pendl til iPhone (deg og sønnen din)

Denne guiden dekker hvordan du installerer **Pendl** på to fysiske iPhones. For daglig bruk anbefales **betalt Apple Developer Program (\$99/år)** på grunn av **App Groups** (delt lagring mellom app og widget) og at du slipper å re-installere hver 7. dag.

## Forutsetninger på Mac

- macOS med **Xcode 16+** (iOS 17+ deployment target)
- Homebrew (brukes av oppsettsskriptet for å installere XcodeGen)

Generer Xcode-prosjektet første gang:

```bash
git clone https://github.com/bjeil/pendl.git
cd pendl
./scripts/setup-xcode.sh
open Pendl.xcodeproj
```

---

## Alternativ 1: Betalt Apple Developer Program (\$99/år) — Anbefalt

### A. TestFlight (best for 2 telefoner uten kabel)

1. **Legg til app-ikon (påkrevd av App Store Connect / TestFlight):**
   - Legg en `1024×1024` PNG (uten gjennomsiktighet / alpha-kanal) i `Sources/PendlApp/Resources/Assets.xcassets/AppIcon.appiconset` via Xcode sin Asset Catalog.
2. **Konfigurer signering og App Groups i Xcode:**
   - Velg prosjektet **Pendl** → åpne **Signing & Capabilities** for **både** target `Pendl` og target `PendlWidget`.
   - Aktiver **Automatically manage signing** og velg ditt **Team**.
   - Kontroller at **App Groups** (`group.no.bjeil.pendl`) er aktivert uten feilmeldinger på **begge** targets.
   - *Hvis `no.bjeil.pendl` allerede er opptatt globalt:* oppdater bundle-ID-ene og App Group-ID-en følgende steder slik at de matcher:
     - `project.yml` (`PRODUCT_BUNDLE_IDENTIFIER` for `Pendl` og `PendlWidget`)
     - `Sources/PendlApp/Resources/Pendl.entitlements`
     - `Sources/PendlWidget/Resources/PendlWidget.entitlements`
     - `Packages/PendlCore/Sources/PendlCore/Constants.swift` (`appGroupIdentifier`)
3. **Opprett appen i App Store Connect:**
   - Gå til https://appstoreconnect.apple.com → **Apps → + → New App**.
   - Velg bundle ID `no.bjeil.pendl` (eller din oppdaterte bundle ID).
4. **Arkiver og last opp:**
   - Sett run destination i Xcode til **Any iOS Device (arm64)**.
   - Velg **Product → Archive** → **Distribute App → App Store Connect → Upload**.
5. **Inviter begge telefonene i TestFlight:**
   - Åpne **TestFlight** i App Store Connect:
     - **Internal Testing** (raskest, ingen Apple-gjennomgang): legg til deg selv og sønnen din under **Users and Access**, og legg begge til i en Internal Testing-gruppe.
     - **External Testing** (krever ikke App Store Connect-rolle for sønnen din): opprett en gruppe og inviter begge e-postadressene (Apple kjører en rask automatisk gjennomgang på første build).
   - Installer gratisappen **TestFlight** fra App Store på begge iPhones, godta invitasjonen og trykk **Install**.
   - Builds er aktive i **90 dager**, og nye oppdateringer kan sendes trådløst (OTA).

### B. Direkte installasjon via Xcode (USB / Wi-Fi)

Hvis du vil hoppe over App Store Connect og TestFlight:

1. Koble hver iPhone til Mac-en med USB og trykk **Stol på / Trust**.
2. Aktiver **Innstillinger → Personvern og sikkerhet → Utviklermodus (Developer Mode)** på begge telefonene (krever omstart).
3. Sett opp **Signing & Capabilities** og App Group `group.no.bjeil.pendl` (steg 2 over) på både `Pendl` og `PendlWidget`.
4. Velg telefonen din øverst i Xcode og trykk **Run (`⌘R`)**. Gjenta for sønnen din sin telefon.
   - Installasjonen er gyldig i opptil **1 år** uten ny signering.

---

## Alternativ 2: Gratis Apple-ID (Personal Team) — Rask test med begrensninger

Du kan teste på begge telefonene uten å betale \$99/år, men med noen viktige begrensninger.

1. Åpne **Xcode → Settings → Accounts** og logg inn med din vanlige Apple-ID.
2. På **både** `Pendl` og `PendlWidget` → **Signing & Capabilities**:
   - Velg ditt **Personal Team**.
   - **Fjern App Groups-capability** fra begge targets (Xcode tillater ikke App Groups på gratis Personal Team).
   - Hvis Xcode klager på at bundle ID er opptatt, endre dem til noe unikt (f.eks. `no.bjeil.pendl.local` og `no.bjeil.pendl.local.widget`).
3. Koble til hver iPhone via USB, aktiver **Utviklermodus (Developer Mode)** (krever omstart), velg telefonen i Xcode og trykk **Run (`⌘R`)**.
4. På hver iPhone: gå til **Innstillinger → Generelt → VPN og enhetsadministrasjon**, trykk på din Apple-ID og velg **Stol på (Trust)**.

**Begrensninger med gratis Apple-ID:**
- **Utløper hver 7. dag:** Appen må kjøres på nytt fra Xcode på begge telefonene én gang i uken.
- **Ingen App Groups:** Hovedappen og widgeten deler ikke egendefinerte ruter eller cache (du kan se status under **Innstillinger → Delt lagring**). Widgeten fungerer fortsatt til testing fordi den henter avganger direkte fra Entur med de innebygde standardprofilene for Sandnes og Stavanger og har egen knapp for profilbytte.

---

## Oppsett på hver iPhone etter installasjon

1. Åpne **Pendl** én gang.
2. Gå til **Innstillinger**:
   - Trykk **Gi posisjonstilgang ved bruk**.
   - Trykk deretter **Aktiver alltid-tilgang (bakgrunnsbytte)** slik at Sandnes/Stavanger kan byttes automatisk i bakgrunnen.
3. På hjemmeskjermen: hold inne på et tomt område → **Rediger / + → Legg til widget** → søk opp **Pendl** → legg til **Medium**, **Large** eller **Small**.
4. *(Valgfritt)* Sjekk retning for **Grevlingveien** under **Profiler → Sandnes**: standard er **Plattform A** (`NSR:Quay:49270`, mot Sandnes via Sandvika). Hvis du også ønsker **Plattform B** (`NSR:Quay:49269`, mot Åsveien), kan den legges til eller endres direkte der.
