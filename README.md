# Vimposter

iOS-app met twee partyspellen: **Imposter** (wie is de spion?) en **Charades** (telefoon op je voorhoofd). Volledig offline, geen advertenties, Nederlandstalig. Het scherm blijft aan zolang de app open is.

## Spellen

### 🕵️ Imposter
Gelijk aan de webversie op [imposter.lxls.nl](https://imposter.lxls.nl/). Iedereen schuift om de beurt het luik omhoog en bekijkt in het geheim zijn woord. Daarna zegt iedereen om de beurt een woord of zin die erbij past, en wordt er gestemd.

- **Klassiek**: de Imposter heeft geen woord, eventueel wel een hint
- **Mysterieus**: de Imposter krijgt een verwant woord en weet zelf niet dat hij de Imposter is, Mr. White krijgt niets
- **Chaos**: zoals Mysterieus, maar het aantal Imposters en Mr. Whites is elke ronde een verrassing
- 3 tot 24 spelers, namen en volgorde worden onthouden
- 28 pakketten met elk 500+ woorden (waarvan 2 voor 18+), waaronder Kids voor kinderen en Algemene Kennis+ met 1.000+ woorden. Of elke ronde een willekeurig pakket (18+ doet daar nooit mee)
- Aftellen, discussietimer (1 tot 10 minuten), stemmen, spanning en uitslag met confetti
- Een uitgestemde Mr. White mag het woord nog raden
- Rondes (3, 5, 7 of 10) met 5 punten per speler van het winnende team en een ranglijst

### 🎭 Charades
Houd de telefoon tegen je voorhoofd, je vrienden beelden het woord uit of omschrijven het.

- Kantel omlaag = goed, kantel omhoog = overslaan (CoreMotion)
- Tikken werkt altijd: rechts = goed, links = overslaan
- Rondetijd 30, 60, 90 of 120 seconden
- 15 categorieën met elk 500+ kaarten (waarvan 1 voor 18+) plus "Alles door elkaar" zonder 18+, record per categorie
- Trilling en iOS-geluiden bij aftellen, goed, pas en einde (ook als de telefoon op stil staat)
- Optioneel: de voorcamera filmt je vrienden tijdens de ronde, met het woord en goed/pas als overlay in beeld. Daarna terugkijken, opslaan in Foto's of delen

## Techniek

- SwiftUI, iOS 17+, iPhone en iPad
- Projectbestand wordt gegenereerd met [XcodeGen](https://github.com/yonaskolb/XcodeGen) uit `project.yml`
- Woordenlijsten staan als JSON in `Vimposter/Resources/`. Bij Imposter is `hint` het woord of de hint voor de Imposter

```
Vimposter/
  App/            App-entry en orientatie-lock
  Models/         Spellogica en woorddata
  Views/          Home, Imposter, Charades en gedeelde stijl
  Resources/      imposter_a/b/c.json, charades.json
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

### Updates zonder nieuwe app-versie

De app haalt bij het opstarten `Vimposter/Resources/wordlists.json` op van de standaardbranch van deze repo (via raw.githubusercontent.com). Staat daar een hoger `version` dan de app heeft, dan downloadt de app alle lijsten (`imposter_a` t/m `imposter_d` en `charades`), controleert ze en gebruikt ze vanaf de volgende start. Lukt iets niet, dan blijven de ingebouwde lijsten in gebruik.

Zo breng je een update uit:

1. Pas de JSON-bestanden in `Vimposter/Resources/` aan.
2. Verhoog `version` in `Vimposter/Resources/wordlists.json` met 1.
3. Commit en push naar de standaardbranch.

Nieuwe bestandsnamen worden niet via de lucht opgepikt: die hebben een nieuwe app-versie nodig.

## Licentie

Copyright 2026 Tygo-lex

Uitgebracht onder de [Apache License 2.0](LICENSE).
