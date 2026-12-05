# Vimposter

iOS-app met twee partyspellen: **Imposter** (wie is de spion?) en **Charades** (telefoon op je voorhoofd). Volledig offline, geen advertenties, Nederlandstalig.

## Spellen

### 🕵️ Imposter
Iedereen krijgt in het geheim hetzelfde woord te zien, behalve de imposter(s). Om de beurt zegt iedereen één woord dat bij het geheime woord past, daarna wordt er gestemd.

- 3 tot 24 spelers, namen worden onthouden
- 1 of meer imposters, optioneel een Mr. White (krijgt geen woord en geen hint)
- Optionele hint voor de imposter, bij meerdere imposters krijgt elk een andere hint
- 14 categorieën met elk 200+ woorden en hints, vrij te combineren
- Kaart omdraaien per speler, discussietimer (1 tot 10 minuten), stemmen, uitschakelen in rondes
- Een ontmaskerde imposter mag nog het woord raden

### 🎭 Charades
Houd de telefoon tegen je voorhoofd, je vrienden beelden het woord uit of omschrijven het.

- Kantel omlaag = goed, kantel omhoog = overslaan (CoreMotion)
- Tikken werkt altijd: rechts = goed, links = overslaan
- Rondetijd 30, 60, 90 of 120 seconden
- 10 categorieën met elk 200+ kaarten plus "Alles door elkaar", record per categorie
- Haptics en geluid bij aftellen, goed en pas

## Techniek

- SwiftUI, iOS 17+, iPhone en iPad
- Projectbestand wordt gegenereerd met [XcodeGen](https://github.com/yonaskolb/XcodeGen) uit `project.yml`
- Woordenlijsten staan als JSON in `Vimposter/Resources/`

```
Vimposter/
  App/            App-entry en orientatie-lock
  Models/         Spellogica en woorddata
  Views/          Home, Imposter, Charades en gedeelde stijl
  Resources/      imposter_a.json, imposter_b.json, charades.json
```

## Lokaal bouwen

```bash
brew install xcodegen
xcodegen generate
open Vimposter.xcodeproj
```

Kies in Xcode je eigen team onder *Signing & Capabilities* om op een toestel te draaien.

## GitHub Actions

Elke push bouwt de app op een macOS-runner:

- een simulator-build (`Vimposter-simulator-app`)
- een unsigned IPA (`Vimposter-unsigned-ipa`)

Beide staan als artifact bij de workflow-run.

Een GitHub Release maken kan op twee manieren:

- Actions → *Build iOS* → *Run workflow*, vul bij *release_version* een versie in (bijv. `v1.0.0`)
- of push een tag: `git tag v1.0.0 && git push origin v1.0.0`

De release krijgt de IPA en de simulator-build als bijlage.

De IPA is niet ondertekend. Installeren op een toestel kan via sideloading (bijv. AltStore of Sideloadly) met je eigen Apple ID.

## Woordenlijsten aanpassen

Imposter-formaat:

```json
{ "id": "eten", "name": "Eten & Drinken", "emoji": "🍕",
  "words": [ { "word": "Pizza", "hint": "Italiaans" } ] }
```

Charades-formaat:

```json
{ "id": "acties", "name": "Acties", "emoji": "🏃", "color": "#E63946",
  "words": [ "Fietsen", "Tanden poetsen" ] }
```

## Licentie

Copyright 2026 Tygo-lex

Uitgebracht onder de [Apache License 2.0](LICENSE).
