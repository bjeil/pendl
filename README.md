# Pendl

Stedsbasert iOS-widget og følgeapp (Swift, SwiftUI, WidgetKit, AppIntents) som viser de **3 neste avgangene** for buss og tog via **Entur Journey Planner v3** — ferdig satt opp for pendling mellom **Sandnes** og **Stavanger**, med støtte for å legge til og endre egne profiler, holdeplasser, spor og linjer.

## Standardprofiler og verifiserte Entur-ID-er

| Profil | Linje | Holdeplass | Spor / plattform | Entur-ID-er |
| --- | --- | --- | --- | --- |
| **Sandnes** | **26** (buss) | Grevlingveien | Plattform A (mot Sandnes via Sandvika)* | `NSR:StopPlace:28687`, `NSR:Quay:49270`, `KOL:Line:8_2005` |
| **Sandnes** | **L5** (tog) | Sandnes sentrum stasjon | Spor 5 (mot Stavanger) | `NSR:StopPlace:702`, `NSR:Quay:1145`, `GOA:Line:59` |
| **Sandnes** | **26** (buss) | Sandnes bussterminal Ruten | Dynamisk (viser live plattform) | `NSR:StopPlace:60623`, `KOL:Line:8_2005` |
| **Stavanger** | **L5** (tog) | Stavanger stasjon | Dynamisk (spor 1, 3 eller 4) | `NSR:StopPlace:61291`, `GOA:Line:59` |
| **Stavanger** | **26** (buss) | Sandnes bussterminal Ruten | Dynamisk (viser live plattform) | `NSR:StopPlace:60623`, `KOL:Line:8_2005` |

\* Grevlingveien har også plattform B (`NSR:Quay:49269`, mot Åsveien). Dette kan endres direkte i appen under **Profiler → Sandnes**.

## Kom i gang i Xcode

Prosjektet bruker [XcodeGen](https://github.com/yonaskolb/XcodeGen) slik at `Pendl.xcodeproj` ikke trenger å sjekkes inn i git.

1. Klon repoet på en Mac med **Xcode 16+** (iOS 17+ deployment target).
2. Generer Xcode-prosjektet:
   ```bash
   ./scripts/setup-xcode.sh
   ```
   *(eller manuelt: `brew install xcodegen && xcodegen generate`)*
3. Åpne prosjektet:
   ```bash
   open Pendl.xcodeproj
   ```
4. **Kjøring i iOS Simulator:** Velg scheme `Pendl` og en iPhone-simulator, og trykk **Run (`⌘R`)**.
5. **Kjøring på fysisk iPhone:**
   - Åpne **Signing & Capabilities** for både `Pendl` og `PendlWidget`.
   - Velg ditt Apple **Team**.
   - Kontroller at **App Groups** har `group.no.bjeil.pendl` aktivert på begge targets. *(Merk: App Groups krever betalt Apple Developer Program-konto på fysisk enhet. Uten App Group faller lagringen automatisk tilbake til lokal `Application Support/Pendl`, slik at appen fortsatt kan kjøres, men appen og widgeten deler ikke lenger innstillinger/cache.)*
   - Se [docs/DEPLOY.md](docs/DEPLOY.md) for komplett steg-for-steg-guide for installasjon på to iPhones (TestFlight, direkte Xcode-installasjon og gratis Apple-ID).

## Arkitektur

```text
Packages/PendlCore/          # Ren Foundation Swift Package (testbar med `swift test`)
  Sources/PendlCore/
    Constants.swift          # App Group ID, Entur-endepunkter, cache TTL, hysterese
    Models/                  # CommuteProfile, RouteWatch, Departure, DefaultConfiguration, m.m.
    Services/                # EnturClient, ProfileResolver, SharedStore, DepartureRepository, TimelineBuilder, DeepLink
  Tests/PendlCoreTests/      # Enhetstester for ID-er, GPS/hysterese, decoding, tidslinje, lagring og deep links

Sources/SharedIntents/       # AppIntents delt mellom hovedapp og widget
  WidgetIntents.swift        # SwitchProfileIntent & RefreshDeparturesIntent

Sources/PendlWidget/         # WidgetKit-utvidelse (small, medium, large)
  PendlTimelineProvider.swift
  PendlWidget.swift
  Views/                     # SmallWidgetView, MediumWidgetView, LargeWidgetView, WidgetLineBadge

Sources/PendlApp/            # Hovedapp i SwiftUI (iOS 17+)
  PendlApp.swift
  AppState.swift
  Services/                  # LocationService (CoreLocation + geofencing) & BackgroundRefreshService
  Views/                     # DeparturesView, RouteDetailView, ProfilesManagementView, ProfileEditorView, AddRouteView, SettingsView
```

## Funksjoner

- **Widget-størrelser:**
  - **Medium:** Aktiv profil-header med interaktiv profilbytte-knapp (`Auto` / `Sandnes` / `Stavanger`) og oppdateringsknapp, opptil 3 rader med 3 avganger per rad.
  - **Large:** Interaktive profil-piller, opptil 5 ruter med avgangskort, plattform/spor, forsinkelse og sist oppdatert-tidspunkt.
  - **Small:** Favorittrute (stjernemerket i appen) med 3 neste avganger og kompakt knapp for å bytte profil.
- **Deep link:** Trykk på en rute i widgeten (`pendl://route/<profil>/<rute>`) åpner appen rett på alle kommende avganger (opptil 25 stk) for ruten.
- **Automatisk stedsbytte:** Bruker `CoreLocation` geofencing (`CLCircularRegion`) og significant location changes i hovedappen, med 400 m hysterese rundt grenseområdet (f.eks. Forus) for å unngå vingling.
- **Manuell overstyring:** Bytt mellom `Auto` og spesifikk profil rett fra widgeten eller øverst i appen.
- **Fleksibel redigering:** Søk opp valgfrie holdeplasser i hele Norge via Entur Geocoder, velg konkret spor/plattform og linje, og juster stedsradius per profil.

## Entur API

- Bruker offentlig **Entur Journey Planner v3 GraphQL** (`https://api.entur.io/journey-planner/v3/graphql`) og **Geocoder v1** (`https://api.entur.io/geocoder/v1/autocomplete`).
- Ingen hemmelig API-nøkkel kreves for disse endepunktene — kun en beskrivende `ET-Client-Name`-header (standard: `bjeil-pendl-ios`, kan endres under **Innstillinger**).
- Hvis sanntidsdata mangler (`realtime: false`), vises planlagt avgangstid med grå prikk i stedet for grønn.
- Ved nettverksfeil beholdes sist lagrede avganger i cache med tydelig varsel.

## Kjente begrensninger å være klar over

- **WidgetKit-oppdatering:** iOS styrer selv hvor ofte widgets oppdateres (typisk hvert 10–20 min ved normal bruk). Flere fremtidige tidslinjepunkter legges inn for å holde nedtellinger (`4 min`) og avgangsfjerning oppdatert lokalt mellom API-kall.
- **Bakgrunnsposisjon:** Automatisk bytte mellom Sandnes og Stavanger mens appen er lukket krever posisjonstilgang **«Alltid»**. Uten dette brukes sist kjente posisjon og manuell overstyring i widgeten.
- **Ingen Linux-kompilering av iOS UI:** Repoet inkluderer en GitHub Actions-arbeidsflyt på `macos-latest` (`.github/workflows/ios-ci.yml`) som kjører `swift test`, `xcodegen generate` og `xcodebuild` for iOS Simulator.