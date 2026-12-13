# Android 3D-arena’s · fase 5A

## Keuzes voor de renderer

De 3D-kwaliteit bij het starten van het gevecht bepaalt de beide renderlagen.
Deze keuze blijft ook gelden als de speler tijdens de voorbereiding een ander
profiel kiest. Het volgende gevecht gebruikt het nieuwe profiel. Dezelfde
opbouw geldt met en zonder vooraf klaargezette arena. De 2D-weergave en de
kwaliteit op desktop blijven onafhankelijk.

- Low begrenst de korte zijde van het 3D-beeld op 480 pixels, voorheen 540.
  Op 1280 × 720 daalt de resolutie van 960 × 540 naar 853 × 480, ongeveer
  21% minder pixels per laag. Kleinere schermen worden niet opgeschaald.
  De interface behoudt haar resolutie.
- De tweede laag levert lichtinformatie voor het materiaal van de modellen.
  De shader leest die op dezelfde schermcoördinaten als in de hoofdlaag.
  Daarom blijven de afmetingen gelijk en blijft de laag zelf bestaan.
  Op Low stonden schaduwen al uit. De tweede laag bouwt daarom geen terrein,
  gras, tribunes of tweede hemel meer op. De lichtbronnen, het omgevingslicht
  en het dag-nachtritme blijven werken. De bestaande diagnostische optie
  voor een volledige tweede scène blijft beschikbaar.
- Low gebruikt minder segmenten voor rotsen aan de kust en in de grot en
  laat het kleinste puin weg. De vloer, het waterpeil, de camerastand en de
  posities van de spelers veranderen niet.
- Op Low gebruikt het stadion vijf rijen bewegende silhouetten per tribune.
  Vier afzonderlijke groepen laten de renderer onzichtbare tribunes overslaan.
  De 96 afzonderlijk geanimeerde toeschouwers en de volledige achtergrondgroep
  blijven vanaf Medium behouden. Low laat de gloed van het stadion weg.
- Low en Medium genereren minder gras. De dichtheid neemt af in de verte.
  De vaste oorsprong van het gevecht voorkomt dat gras bij een cameradraai
  opnieuw moet worden opgebouwd. Land en water kunnen een ander middelpunt
  hebben. De cache houdt gereduceerde varianten gescheiden van de volledige
  buffers voor High en Ultra.

## Testopzet

Op 13 december 2026 draaiden twee afzonderlijke offline debug-APK’s met
dezelfde standaardcamera op de Android 13-emulator met 2 GiB RAM, twee
x86_64-kernen, 1280 × 720 en Godot 4.6.2 Mobile. De eerste poging met de
host-GPU bleef bij het opstarten hangen en de emulator viel uit. Voor beide
vergelijkbare runs is Vulkan via SwiftShader gebruikt met de emulatoroptie
voor uitgeschakelde frame pacing. Software-rendering en het aantal getekende
driehoeken voorspellen geen FPS op een fysieke telefoon.

De test bouwt de twee echte arenaweergaven op en tekent een bol met de
twee materiaalshaders. De bol is in de tellingen inbegrepen. Na 15 frames
controleert de test de belichting in het centrum en leest per viewport de
tekenopdrachten en geometrie uit. De test gebruikt geen modeldownloads,
aanvallen of netwerkverbinding. De trace bevat ook de eenmalige bouwtijd.
Door opwarming, achtergrondwerk en emulatie is die ongeschikt voor een
uitspraak over laadtijden op echte toestellen.

## Meetresultaten

De kolommen voor de hoofdlaag tonen de door Godot gemelde tekenopdrachten
en driehoeken voor de vaste camera. De laatste kolom telt alle opgebouwde
geometrieobjecten van het decor in de lichtlaag, inclusief onzichtbare.

| Arena | Profiel | Tekenopdrachten voor → na | Driehoeken voor → na | Verschil driehoeken | Decor lichtlaag voor → na |
| --- | --- | ---: | ---: | ---: | ---: |
| Grot | Low | 71 → 50 | 40.710 → 14.590 | −64,2% | 132 → 0 |
| Zee | Low | 37 → 37 | 22.674 → 9.754 | −57,0% | 41 → 0 |
| Stadion | Low | 161 → 41 | 605.680 → 137.882 | −77,2% | 443 → 0 |
| Grot | Ultra | 71 → 71 | 40.710 → 40.710 | 0% | 132 → 132 |
| Zee | Ultra | 37 → 37 | 22.674 → 22.674 | 0% | 41 → 41 |
| Stadion | Ultra | 161 → 161 | 608.582 → 608.582 | 0% | 443 → 443 |

De lichtlaag tekende bij alle metingen één bol in één opdracht. De vorige
versie sloeg het tekenen van veel decor al over. Low bespaart nu ook het
opbouwen en bijhouden daarvan. De Ultra-opnamen van de grot waren identiek.
De zeeproef na de wijziging zet het tijdstip vast op het middaguur om het
licht van de twee lagen te vergelijken. De nulmeting gebruikte de wereldklok.
Vergelijk daarom bij de zee de geometrie en niet de kleur van de beelden.
De test meldt een bestaande waarschuwing voor de UID van de gegenereerde
testscène en een waarschuwing voor schermreflecties in het Ultra-stadion.
De Mobile-renderer biedt dit laatste effect niet.

Het generieke grasveld leverde 4.477 exemplaren op Low, 27.507 op Medium
en 95.757 op zowel High als Ultra. Voor deze telling gebruikt de proef de
werkelijke plaatsingsregels en terreinhoogtes met een eenvoudig testvlak.
Het externe bospakket was in het slot niet aanwezig. Controleer het uiterlijk
van de vegetatie met dat pakket en valideer de volledige gevechten op fysieke
hardware voordat hier conclusies over langdurige speelbaarheid aan worden
verbonden.

## Herhalen

Gebruik het toegewezen slot en de eigen emulator. Voor de twee APK’s
wordt hetzelfde testpakket gebruikt. Bewaar de meetgegevens van iedere
run in de eigen uitvoermap voordat de volgende start.

```sh
base=.worktrees/slot-b/frontend
ops/worktrees/slot-env slot-b -- godot --headless --path "$base" \
  --script res://tests/android_arena_quality_check.gd

out="$base/.tmp/profiles/arena-check"
ops/worktrees/slot-env slot-b -- python3 "$base/tools/export_battle_entry_web_qa.py" \
  --suite android-arena-quality --platform android --android-renderer mobile \
  --architecture x86_64 --emulator-frame-pacing-off --java /usr/lib/jvm/default \
  --sdk "$HOME/Android/Sdk" --output "$out"
serial=emulator-5592
package=com.pokeaether.arenaquality.slot_b
adb -s "$serial" emu avd name
adb -s "$serial" install --no-incremental -r "$out/android-arena-quality.apk"
adb -s "$serial" shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$package"
adb -s "$serial" logcat --pid="$(adb -s "$serial" shell pidof "$package" | tr -d '\r')" -s godot
# Stop na BATTLE_ENTRY_WEB_QA_COMPLETE met resultaatcode 0.
adb -s "$serial" exec-out run-as "$package" cat files/android-arena-quality-details.json > "$out/result.json"
adb -s "$serial" shell am force-stop "$package"
```
