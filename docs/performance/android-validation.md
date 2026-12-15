# Android-prestaties controleren voor een volgende release

De [eindbeoordeling van fase 30](android-final-assessment-2026-12-15.md)
beschrijft de uitkomsten per geheugengrootte en de resterende risico's.

Voer deze gerichte proef uit bij wijzigingen aan kaarten, avatars, sprites,
gevechten of grafische instellingen. Herhaal hem ook op de kandidaatbuild.
Bewaar de uitvoer lokaal in een **nieuwe** map per run. Leg alleen samengevatte
waarden, de broncommit, de opstelling en bekende afwijkingen vast in Git.
De [eerste vergelijking](android-validation-2026-12-14.md) beschrijft de uitkomst en de beperkingen.
Zie de [metingen van fase 13](android-battle-headroom-2026-12-14.md) voor de
uitsplitsing van de eerste 2D-frames, de lege Pokédex en het geheugengebruik.

## Offline proef

Werk vanuit de gamewerkruimte in het toegewezen slot. Onderstaande opdrachten
gebruiken slot-b als voorbeeld. Vereist zijn de projectversie van Godot met
exporttemplates, Android SDK, JDK en de lokale sprites van de werkruimte.
Gebruik een eigen, lege Android 13-emulator met twee x86_64-kernen, 2 GiB RAM,
1280 × 720, Vulkan en de GPU van de host. Controleer de naam vóór installatie.
Gebruik voor een ander slot ook het bijbehorende pakket, poortnummer en AVD.

De standaardexport maakt een afzonderlijke debug-APK zonder internettoegang.
Deze APK bevat een ingebouwde gevechtsherhaling, een vaste selectie sprites
en een lijst toegestane scenario's. De runner weigert fysieke apparaten,
andere AVD-namen en reeds gebruikte uitvoermappen. Elk scenario start in een
nieuw proces. De runner stopt alleen het testpakket. Houd de emulator vrij
voor de test, zonder nieuwe exports of andere zware taken op dezelfde host.

```sh
set -e
slot=slot-b
base=".worktrees/$slot/frontend"
run="$base/.tmp/android-validation/$(date +%Y%m%d-%H%M%S)"
serial=emulator-5592
avd=MemoryBudget33
ops/worktrees/slot-env "$slot" -- python3 "$base/tools/export_battle_entry_web_qa.py" \
  --suite android-validation --platform android --android-renderer mobile \
  --architecture x86_64 --emulator-frame-pacing-off --java /usr/lib/jvm/default \
  --sdk "$HOME/Android/Sdk" --output "$run/export"
adb -s "$serial" emu avd name | tr -d '\r' | grep -Fx "$avd"
adb -s "$serial" install --no-incremental -r "$run/export/android-validation.apk"
run_android_cases() {
  ops/worktrees/slot-env "$slot" -- python3 "$base/tools/run_android_validation.py" \
    --serial "$serial" --avd "$avd" "$@"
}
run_android_cases --output "$run/host" memory crowd stalls transitions profiles interface advice model-memory session field
python3 "$base/tools/performance/android_field_report.py" "$run/host/field/result.json"
run_android_cases --output "$run/control60" --stalls-fps 60 stalls
run_android_cases --output "$run/host" soak
python3 "$base/tools/performance/android_validation.py" "$run/host" --soak --strict > "$run/comparison.json"
```

## Stad met volledige interface

Voer de [stadsproef van fase 15](android-world-headroom-2026-12-14.md)
apart uit met de bovenstaande APK en functie. Gebruik een nieuwe map per poging.

```sh
run_android_cases --output "$run/city" world
python3 "$base/tools/performance/android_validation.py" "$run/city" --world --strict > "$run/city/comparison.json"
```

De proef laadt Cerulean City via de wereldscène, met HUD, lokale NPC's en
25 gesimuleerde spelers. Drie keer volgen vijf seconden stad en vijf
seconden 2D-herhaling. Daarna verschijnen vijf seconden lang twee extra
overgangspijlen in beeld. Controleer `world/city.png`, `world/battle.png`
en `world/hints.png`. De proef opent ook Skills en Mounts en controleert
dat een geopend paneel opnieuw gebruikt wordt.

Code 1 betekent ongeldige meetgegevens. Code 2 vraagt aandacht voor
minder dan 29,5 FPS, een frame boven 100 ms, een PSS-meting vanaf 500 MiB
of een overgang vanaf 100 ms. `readyMs` eindigt bij terugkeer uit
`start_battle_replay`, `drawMs` na het eerstvolgende getekende frame.
Dat frame kan nog de overgang tonen. De PSS-metingen zijn losse
steekproeven. De proef meet geen live serververkeer of opstartpiek.

Vanaf [fase 28](android-battle-transition-2026-12-15.md) bevat elke
gevechtsherhaling ook `reveal`. De klok begint bij dezelfde aanroep als
voor `drawMs`. Direct na elk getekend frame controleert de proef de
zichtbaarheid en dekking van de gevechtsinterface. `firstMs` is de tijd
tot de eerste positieve dekking, `fullMs` de tijd tot volledige dekking.
`frames` telt de zichtbare beelden tot en met dat laatste beeld. Dit meet
de overgang in de engine. Invoervrijgave en fysieke schermvertraging
vallen buiten deze meting. De proef wacht geen extra frames en verandert
het meetvenster voor FPS niet.

Het rapport toont het eerste gevecht (`reveal.first`) en de mediaan van
de volgende gevechten (`reveal.repeatMedian`) apart. Oudere reeksen zonder
deze gegevens blijven geldig. Ontbrekende metingen binnen een reeks of
een onmogelijke volgorde van de tijdstippen maken de reeks ongeldig.

### Geheugen per menu

Vanaf [fase 24](android-menu-memory-2026-12-15.md) bevat `world/result.json`
ook `menuSamples`. Na de laatste meting van de pijlen volgt een beginmeting
en daarna een meting met 120 chatregels. Dan volgen instellingen, regiokaart,
PC, PvP, inventaris en Pokédex. Elk menu wordt twee keer geopend en gesloten.
De proef wacht telkens vijf getekende frames. Bij sluiten van de inventaris
wacht ze eerst op de stapsgewijze vrijgave van de oude vakken. De PC gebruikt
30 vakken, de inventaris 60 regels en de Pokédex 80 resultaten met lokale
testgegevens. De eerste PvP-keuze is Tournaments, de tweede Custom / Casual.

De bestaande analyse met `--world` toont onder `menus.panels` de verschillen
in proces-PSS, textuurgeheugen, aantal nodes en resources. Voor `open`,
`closed` en `retained` is de voorgaande eindmeting het vertrekpunt. Deze
velden beschrijven respectievelijk de eerste opening, de eerste sluiting en
de tweede sluiting. Voor `reopen` en `secondClose` is de eerste sluiting van
hetzelfde menu het vertrekpunt. `menus.total` omvat ook de chat. De hoogste
menumeting staat in `menus.peakMiB` en telt apart mee voor de grens van
500 MiB. `pssPeakMiB` behoudt de oorspronkelijke meetpunten. Oude rapporten
zonder menureeks blijven bruikbaar. De extra menuacties vóór PvP kunnen wel
de waarde bij het oorspronkelijke PvP-meetpunt beïnvloeden.

#### PvP

Vanaf [fase 27](android-pvp-memory-2026-12-15.md) registreert de wereldproef
vijf extra metingen in `pvpSamples`. De analyse combineert die met de
menugegevens onder `pvpMemory`. Per stap zie je het procesgeheugen
(`pssMiB`) en het verschil in geheugen en aantal nodes met het beginpunt
(`deltaMiB` en `extraNodes`).

- De eerste reeks begint na de tweede sluiting van de PC. `prepared` meet
  het keuzemenu na 250 ms voorbereiding. De meting valt buiten de timer
  voor het openen. Daarna komen `tournaments`, `casual` en `retained`
  uit de bestaande menureeks. De laatste waarde is na de tweede sluiting.
- Na de inventaris- en Pokédex-proeven begint een aparte reeks bij
  `extraBase`. In het verborgen venster selecteert de proef eerst
  `ranked` en dan `sparring`. Ze wisselt nogmaals tussen alle vier modi
  (`repeat`) en controleert hergebruik van de tabbladen. Deze stappen
  meten alleen de lokale interface, zonder wachtrij, catalogusaanvraag
  of eerste zichtbare frame. Beloningen en de AI-infokaart volgen later.

De controle meldt `pvpMemory.pssMiB` vanaf 500 MiB bij een van de vijf
extra meetpunten. De bestaande menugrens blijft apart. Oudere rapporten
zonder `pvpSamples` blijven leesbaar.

#### Inventaris

Vanaf [fase 26](android-bag-memory-2026-12-15.md) registreert `bagSamples`
acht extra metingen. De proef toont eerst het lege inventarisvenster
(`shell`). Bij 60 leenregels meet ze de bovenkant (`top`), de onderkant
(`bottom`) en de terugkeer naar boven (`back`). Na de tweede sluiting van
de Pokédex volgt een aparte proef met 240 leenregels. Deze meet de
uitgangswaarde (`largeBase`), de bovenkant (`largeTop`), de onderkant
(`largeBottom`) en de sluiting na opruimen (`largeClose`). Bij elke
paginameting controleert de proef of alle zichtbare vakken een pictogram
en een aantalaanduiding hebben.

De analyse toont onder `bag` per stap het aantal opgebouwde pictogrammen
(`icons`) en het totale procesgeheugen (`pssMiB`). De verschillen in nodes
en PSS (`extraNodes`, `deltaMiB`) zijn voor `shell` gemeten vanaf de tweede
PvP-sluiting, voor de 60 regels vanaf `shell` en voor de 240 regels vanaf
`largeBase`. Een waarde vanaf 500 MiB geeft `bag.pssMiB` in `review`.
De 240 regels vallen buiten `menus.peakMiB`. Rapporten zonder `bagSamples`
blijven bruikbaar.

#### Chat

Vanaf [fase 25](android-chat-memory-2026-12-15.md) bevat de proef vier
extra meetpunten in `chatSamples`. Na de beginmeting van de menu's vult de
proef de geschiedenis met vooral systeemmeldingen (`system`). Ze vervangt
daarna twee keer alle 120 regels door een mix van berichten, vertalingen
en bijlagen (`mixed1`, `mixed2`). De proef scrolt terug naar het oudste
bericht (`top`) en controleert de afzender en de tekst. Na terugkeer naar
beneden volgt de menumeting `chat`. Die bevat vanaf nu de gemengde chat.
Vergelijk de eerdere systeemproef met `system`.

Onder `chat` toont de analyse per meetpunt het aantal aanwezige
`RichTextLabel`-velden zonder sjabloon (`labels`), het procesgeheugen
(`pssMiB`) en de verschillen in nodes en PSS met de beginmeting van de
menu's (`extraNodes`, `deltaMiB`). De controle meldt `chat.pssMiB` zodra
een van deze vier metingen 500 MiB bereikt. Oudere rapporten zonder
`chatSamples` blijven leesbaar.

PSS kan dalen wanneer Android eerder gereserveerd geheugen terugneemt.
Een verschil tussen meetpunten is geen exact aantal bytes van één menu.
Tel proces-PSS en de textuurteller van Godot niet bij elkaar op.

Vanaf [fase 16](android-world-memory-2026-12-14.md) staan bij elk
PSS-meetpunt ook de Godot-tellers in `resources`. Vergelijk
`staticMiB` (actueel), `peakStaticMiB` (hoogste waarde sinds de start),
`textureMiB`, `nodes` en `resources` op hetzelfde moment in de proef.
Deze waarden kunnen overlappen met proces-PSS. Tel ze niet op. Rapporten
uit fase 15 zonder deze tellers blijven bruikbaar.

Vanaf [fase 17](android-startup-battle-2026-12-14.md) bevat elke
herhaling ook `stagesUs` in microseconden. Het rapport toont de medianen
per stap in milliseconden onder `stageMedianMs`.

| Stap | Wat de proef meet |
| --- | --- |
| `instantiate` | De gevechtsscène aanmaken en als herhaling markeren |
| `attach` | De interface koppelen, inclusief momentopname en eerste indeling |
| `collect` | Het aangevraagde omgevingsprofiel ophalen na het koppelen |
| `setup` | Signalen, muziekkeuze en initialisatie van de herhaling |
| `lock` | De wereldinvoer blokkeren en de toestand van de speler bijwerken |
| `nextDraw` | De tijd vanaf terugkeer uit de startfunctie tot het volgende getekende frame |

De aanvraag van het omgevingsprofiel begint vóór `instantiate`. Het
ophalen kan snel gaan doordat het laden al tijdens de opbouw gebeurt.
Gebruik voor de volledige duur `readyMs` en `drawMs` uit dezelfde
herhaling. Afzonderlijke medianen zijn niet optelbaar.

[Fase 23](android-battle-text-2026-12-15.md) splitst het koppelen van het
gevechtsscherm verder uit. `mountUs` bevat de voorbereiding (`prepare`),
opbouw van de indeling (`compose`), toevoegen aan de scèneboom inclusief
`_ready` (`enterTree`), eerste maatvoering inclusief tekst (`fit`) en
koppeling met de chat (`chat`). Deze tijden vallen **binnen** `attach`.
Het rapport toont de eerste overgang onder `mountMs.first` en de mediaan
van de volgende onder `mountMs.repeatMedian`, beide in milliseconden.
Oudere rapporten zonder deze uitsplitsing blijven bruikbaar.

De metingen eindigen voordat de test de optionele panelen opent. Daarna
controleert de test het openen en hergebruiken van de interface, de
vergrendeling van de regiokaart en het laden van het starthuis vanuit
de geëxporteerde wereldscène. De test vraagt geen PC-opslag of
PvP-teams op bij een server. Voor controle op wisselruimte kun je tijdens
een aparte herhaling het testproces bemonsteren met
`adb -s "$serial" shell dumpsys meminfo com.pokeaether.validation.slot_b`.
Kies het pakket van het gebruikte slot en noteer ook de swap-PSS.

## Dertig minuten met de volledige wereldinterface

Zie de [eerste duurmeting van fase 18](android-endurance-2026-12-14.md)
en de [herhaling en chatproef van fase 19](android-chat-battle-2026-12-14.md)
voor de uitkomsten en de invloed van de testomgeving.

Gebruik de offline APK en `run_android_cases` uit de eerste sectie.
Kies een rustige host en houd andere exports, editors en tests waar
mogelijk buiten het meetvenster. De korte controle start twee rondes
van tien seconden. De analyse weigert deze als duurmeting.

```sh
run_android_cases --output "$run/probe" --world-soak --soak-probe world
run_android_cases --output "$run/endurance" --world-soak world
python3 "$base/tools/performance/android_validation.py" "$run/endurance" \
  --world-soak --strict > "$run/endurance/comparison.json"
```

De proef houdt één wereld, de interface en Cerulean City actief.
Elke ronde voegt een lokaal meertalig chatbericht toe. Er volgen 45
seconden stad met 25 bewegende avatars en 15 seconden 2D-herhaling.
De meting controleert elke keer of het gevecht vrijgegeven is. De
opbouw en afsluiting vallen buiten de 1.800 seconden speeltijd.
Na 30 rondes volgen de extra pijlen en de menucontroles van de
korte stadsproef. Gebruik voor het afwisselen van twee kaarten de
afzonderlijke vereenvoudigde proef `soak`.

- `world/result.json` bevat de 30 rondes, exacte p95 van de
  frame-intervallen per onderdeel, het eindtijdstip van het langste
  frame per venster (`peakEndUnix`, klok van Android) en de
  geheugentellers. De eerste en laatste vijf terugkeren zijn in
  `returns` als medianen vergeleken.
- `world/memory.json` bevat PSS en swap-PSS in KiB van hetzelfde
  proces, ongeveer om de 30 seconden. De eerste meting is na tien
  seconden. Een ontbrekend interval boven 45 seconden maakt de
  meting ongeldig.
- `world/host.json` bevat ongeveer om de vijf seconden de hosttijd
  en de geheugenbelasting uit Linux `/proc/pressure/memory`. De
  percentages `some` en `full` zijn gemiddelden over tien seconden.
  Een ontbrekende reeks of een gat van meer dan 15 seconden geeft
  `hostCoverage`. Controleer
  de klokken bij het vergelijken van tijdstippen. Gelijktijdigheid
  alleen toont geen oorzaak aan.

Dezelfde grenswaarden als voor `--world` gelden. Ook een losse
ADB-meting vanaf 500 MiB vraagt aandacht. Een toename van de mediaan
na terugkeer van meer dan 20 MiB proces-PSS, 8 MiB statisch of
textuurgeheugen, of een stijging van het aantal losstaande nodes
leidt tot een signaal. Ook het aantal nodes of resources vraagt aandacht
als de mediaan in elk van de zes blokken van vijf rondes verder stijgt.
Dit zijn praktische grenzen voor heronderzoek.
Een verschil tussen meetvensters bewijst op zichzelf geen geheugenlek.

## Duurtest en batterijbesparing met de release-engine

De [proeven van fase 29](android-endurance-power-2026-12-15.md) gebruiken
dezelfde offline release-engine als de korte stadsproef. Beide hebben een
eigen pakket en een vaste opdracht. De achtervoegsels zijn `.worldsoak`
en `.worldidle`. Gebruik de variabelen en `run_android_cases` uit de
eerste sectie. Voer de twee proeven na elkaar uit op dezelfde emulator.

```sh
measure_android_world() {
  case "$1" in soak|idle) ;; *) return 1 ;; esac
  local mode="$1" out="$run/release-$1"
  ops/worktrees/slot-env "$slot" -- python3 "$base/tools/export_battle_entry_web_qa.py" \
    --suite android-validation --platform android --android-renderer mobile \
    --architecture x86_64 --emulator-frame-pacing-off --java /usr/lib/jvm/default \
    --sdk "$HOME/Android/Sdk" --android-world-release "--world-$mode" --output "$out/apk"
  adb -s "$serial" emu avd name | tr -d '\r' | grep -Fx "$avd"
  adb -s "$serial" install --no-incremental -r "$out/apk/android-world-$mode-qa.apk"
  run_android_cases --output "$out" --android-world-release "--world-$mode" world
  python3 "$base/tools/performance/android_validation.py" "$out" "--world-$mode" > "$out/report.json"
}
measure_android_world soak
measure_android_world idle
```

De duurtest gebruikt de dertig rondes hierboven. Per ronde is `cpuMs`
het verschil tussen twee metingen van `android.os.Process.getElapsedCpuTime()`
in de app. De analyse telt de CPU-tijd van alle threads samen en deelt
die door de verstreken tijd. `power.cpuMsPerSecond` kan daardoor meer dan
1.000 bedragen. De eerste en laatste vijf rondes hebben elk een eigen
gemiddelde. De proef leest per ronde ook de Android-spaarstand en de
warmtestatus. Een onbekende warmtestatus (-1) telt niet mee voor het
maximum. Oudere proeven zonder deze gegevens blijven leesbaar.

De afzonderlijke proef `--world-idle` houdt de batterijbesparingsmodus
van de game aan. De speler staat stil tussen 25 bewegende avatars. De
proef wacht de echte drempel van 60 seconden af en simuleert een aanraking
in de sessieregeling. Drie vensters van 15 seconden meten achtereenvolgens
30, 15 en weer 30 FPS. `cpuChangePercent` vergelijkt de CPU-tijd per
seconde tijdens inactiviteit met het gemiddelde van de twee 30 FPS-vensters.
Een negatieve uitkomst betekent minder CPU-tijd. Controleer `review` voor
een afwijkend tempo, frames boven 100 ms of een CPU-meting die niet onder
beide referentiemetingen ligt.

De emulator meet geen energie in mWh, batterijduur of fysieke temperatuur
van een telefoon. Het aantal frames en de CPU-tijd geven alleen een
indicatie van het werk dat de app doet. Voor een batterijclaim is een
afzonderlijke proef op een fysiek toestel nodig.

## Geheugen tijdens het opstarten

Voer de volgende opdracht apart uit voor de [opstartproef van fase 14](android-startup-stability-2026-12-14.md).
Gebruik dezelfde offline APK en dezelfde functie als hierboven.

```sh
for attempt in 1 2 3; do
  run_android_cases --output "$run/startup-$attempt" --startup-memory field
done
```

In elke map bevat `field/startup.json` de verstreken seconden, proces-PSS
en indien beschikbaar swap-PSS in KiB. De runner leest het geheugen van
het gestarte proces via ADB, wacht telkens 200 ms en stopt de extra
metingen bij het eerste signaal `SESSION_LIVE`. De hoogste steekproef
per proces kan een korte piek missen. Meet frametijden altijd in aparte
processen zonder deze optie. De route gaat na het laden nog naar Home
en controleert de hervatting.

Gebruik voor de volledige wereldscène een eigen proces per herhaling.

```sh
run_android_cases --output "$run/city-startup" --startup-memory world
```

In dit geval stopt de extra meting bij het eerste signaal
`WORLD_SAMPLE city`. De runner bewaart de metingen in `world/startup.json`
en maakt de stadsproef af zonder naar Home te gaan. Houd de resultaten
apart van de gewone stadsproef vanwege de extra belasting van ADB.

Sinds [fase 20](android-world-peak-2026-12-14.md) bevat elke steekproef
ook de laatste bekende laadstap (`stage`) en, waar beschikbaar, de
geheugendruk op de Linux-host (`host`). De stappen zijn bij benadering.
Het proces kan al verder zijn terwijl ADB de meting uitvoert. Gebruik
de regels `WORLD_LOADING` in `world/runtime.log` om te zien tussen welke
twee meetpunten de cumulatieve geheugenpiek van Godot stijgt.
`hud_script` markeert het begin van de scriptlading, `hud_scene` het
einde daarvan en het begin van de interfacescène. Na de drie gevechten
markeren `pvp_before` en `pvp_after` de eerste opening van de PvP-ruimte.
De momentopname `WORLD_SAMPLE pvp` valt buiten de opstartmeting.
De analyse met `--world` of `--world-soak` vermeldt deze waarde als
`pvpPssMiB` en telt hem mee bij het bepalen van `pssPeakMiB`. Oudere
metingen bevatten geen PvP-momentopname.
Tel de interne Godot-tellers niet bij de proces-PSS op.

Vanaf [fase 21](android-memory-breakdown-2026-12-15.md) neemt
`--world` ook `world/startup.json` mee als dat bestand aanwezig is.
`startupPeak` bevat de hoogste bemonsterde proces-PSS met de gelijktijdige
swap-PSS en de PSS-kolom uit Androids App Summary voor zover beschikbaar.
Ontbrekende categorieën blijven afwezig. Tel de swap of de categorieën
niet bij het totaal op. De categorie Native Heap omvat ook geheugen van
de engine. Je kunt daaruit geen afzonderlijke Godot-allocaties afleiden.

De korte en lange stadsproef meten na de gevechten de eerste opening
van de PvP-ruimte via het keuzemenu. `pvpMs.menuFirstDraw` loopt tot het
eerste getekende menu. `choiceMaxFrame` is de langste tijd tussen twee
frames tijdens een keuzeperiode van circa 250 ms. `firstDraw` loopt
vanaf de keuze voor Tournaments tot het eerste getekende frame van de
ruimte. Dit omvat wachten op het script, opbouw, vertaling, tonen en
tekenen. `script` meet alleen de tijd die de selecterende speler dan
nog wacht. `reopen` meet de aanroep voor Custom / Casual zonder te
wachten op een nieuw frame. De analyse signaleert vanaf 100 ms voor elk
van deze vier tijdmetingen en vanaf 500 MiB voor de opstartpiek.
Oudere resultaten blijven leesbaar zonder de nieuwe tijden. In fase 20
eindigde de eerste meting al vóór het tekenen en ontbrak het keuzemenu.

## Debug en release vergelijken

De [vergelijking van fase 22](android-templates-2026-12-15.md) gebruikt de
korte stadsproef. Bouw beide varianten vanuit dezelfde commit voordat
de metingen starten. Gebruik de variabelen, debugexport en functie
`run_android_cases` uit de offline proef hierboven. De andere scenario's
hoef je hiervoor niet uit te voeren.

De optie `--android-world-release` kiest de lokale release-engine.
Godot exporteert een ongetekende offline APK voor x86_64. Daarna tekent
`apksigner` uit Android Build Tools 35.0.1 het pakket met de lokale
debugsleutel van het slot. Deze test gebruikt een eigen pakket met het
achtervoegsel `.worldrelease` en is ongeschikt voor distributie.
De vaste stadsproef levert zijn JSON via het proceslog, omdat
`run-as` niet beschikbaar is voor dit pakket. De runner controleert de
volgorde en lengte van de delen, de voltooiingscode en de template.
De schermafbeeldingen worden in beide versies gemaakt. Alleen de
debugproef haalt ze op.

```sh
ops/worktrees/slot-env "$slot" -- python3 "$base/tools/export_battle_entry_web_qa.py" \
  --suite android-validation --platform android --android-renderer mobile \
  --architecture x86_64 --emulator-frame-pacing-off --java /usr/lib/jvm/default \
  --sdk "$HOME/Android/Sdk" --android-world-release --output "$run/release-qa"

measure_android_template() {
  name="$1"
  variant="$2"
  shift 2
  case "$variant" in
    debug) apk="$run/export/android-validation.apk" ;;
    release) apk="$run/release-qa/android-world-release-qa.apk"
             set -- --android-world-release "$@" ;;
    *) return 1 ;;
  esac
  adb -s "$serial" emu avd name | tr -d '\r' | grep -Fx "$avd"
  adb -s "$serial" install --no-incremental -r "$apk"
  run_android_cases --output "$run/compare/$name" "$@" world
}

measure_android_template mem1 release --startup-memory
measure_android_template mem2 debug --startup-memory
measure_android_template mem3 debug --startup-memory
measure_android_template mem4 release --startup-memory
measure_android_template time1 debug
measure_android_template time2 release
measure_android_template time3 release
measure_android_template time4 debug
# Herstart voor de tweede opstartreeks dezelfde testemulator zonder snapshot.
measure_android_template mem5 debug --startup-memory
measure_android_template mem6 release --startup-memory
measure_android_template mem7 release --startup-memory
measure_android_template mem8 debug --startup-memory
python3 "$base/tools/performance/android_validation.py" "$run/compare" \
  --world-templates --strict > "$run/templates.json"
```

De analyse vergelijkt de medianen per template. De kolom `delta` is
release min debug. Alleen de proeven met `startup.json` bepalen de
opstartpiek. De overige proeven bepalen het geheugen tijdens het spelen
en de tijden. De groepen moeten per meetsoort evenveel debug- en
releaseresultaten bevatten. De analyse controleert onder meer Godot,
GPU, resolutie, architectuur en profiel. Bij `--strict` verwijst code 2
naar aandachtspunten per proef onder `review`.

In de release-engine kunnen de interne tellers voor statisch geheugen
overal nul zijn. Het rapport toont daarvoor `null`. Gebruik voor de
vergelijking de proces-PSS. Een nul voor losstaande nodes in de
releaseproef bewijst evenmin dat er geen geheugenlekken zijn.

## Resultaten beoordelen

De vergelijking met `android_validation.py --soak --strict` geeft code 0 bij een volledige meting zonder signalen,
1 bij ongeldige invoer en 2 bij een aandachtspunt. Bij 2 staat het rapport
al op schijf. Zonder `--soak` volstaan memory, crowd, stalls, profiles,
interface en advice als snelle controle. Zonder `--strict` blijven de signalen in de
JSON zichtbaar. Voer de unittests uit met
`python3 -m unittest discover -s tests -p test_android_validation.py` vanuit
de frontend van het slot.

Voor een korte diagnose kun je in een aparte map twee rondes van 24 seconden
met vijf seconden tussen de geheugenmetingen draaien.

```sh
run_android_cases --output "$run/probe" --soak-probe soak
```

De runner verwijdert de markering voor deze proef bij de volgende gewone
duurtest. Het vergelijkingsscript weigert de verkorte proef. Alleen de
volledige duurtest telt voor het geheugen- en framedoel.

Voor arena's en effecten herstart je de eigen AVD met `-gpu swiftshader`
en dezelfde overige opties. Controleer de naam, installeer dezelfde APK
opnieuw indien nodig en voer in dezelfde shell de volgende opdracht uit.

```sh
run_android_cases --output "$run/software" arena-quality move-budget
```

Vergelijk de aantallen objecten en de schermafbeeldingen van grot, zee en
stadion op Low en Ultra. De effectenproef doorloopt tien aanvallen tweemaal
per kwaliteit. SwiftShader meet geen snelheid van een mobiele GPU. Houd
deze resultaten apart van de 2D-reeks. Bekijk in `host/profiles` ook de
vier menu's en de vier stadsbeelden bij regen. Controleer tekst, zichtbare
spelers, naamplaatjes, terreindetails, licht en weer bij dezelfde uitsnede.
Controleer bij `session` dat de app na Home met dezelfde proces-ID hervat.

## Interpretatie

- `memory` controleert ook of de tabellen voor goedgekeurde modellen en
  3D-aanvalspunten buiten alle 2D-meetmomenten blijven. `static_bytes` is
  Godot-geheugen. Gebruik Android-PSS uit de duurtest voor de procesgrens.
- `transitions` vergelijkt de oude volgorde met gelijktijdig uitfaden en
  laden. De test gebruikt de echte kaartlader met een timer van dezelfde
  duur als de uitfade. Hij wisselt de volgorde over vier paren. Vergelijk
  de medianen in `transitions/result.json`. Het plaatsen van de kaart en
  de serverreactie vallen buiten deze meting.
- `stalls` wisselt bij twee vervangingen van de 120 items de volgorde én
  het hoofdlettergebruik van de namen. Zo blijft de lijst met iconen
  gelijk en moeten alle vakjes opnieuw worden opgebouwd. Het meetvenster
  eindigt als alle nieuwe vakjes er zijn en de oude zijn verwijderd.
  `bag.peakMs` toont het langste interval van de drie opbouwen. Eén
  interval boven 50 ms levert een signaal op. De hergebruikproeven in
  `bag.unchangedMs`, `bag.quantityMs` en `bag.reorderMs` meten alleen
  de synchrone verwerking van de wijziging.
- `memory.deferred_art` controleert na de tijdmetingen of de app in 2D
  achtergronden en extra terreineffecten op aanvraag kan laden. De test
  schakelt ook tijdens het laden snel tussen tonen en verbergen.
- `soak.pssBelow450` toont de extra geheugenreserve uit fase 11. De grens
  voor de bestaande strenge controle blijft 500 MiB. Beide velden gebruiken
  de hoogste ongeronde steekproef.
- In de duurtest is `p95Ms` het 95e percentiel van alle frame-intervallen
  per spelonderdeel. Voor oude metingen blijft dat veld leeg. De bestaande
  beoordeling via `p95UpperMs` gebruikt nog steeds dezelfde klassen.
- `tools/performance/android_reference.json` bevat de historische voor- en
  nametingen per deelproef en een referentie bij 30 FPS uit fase 9.
  Controleer buiten de tool ook CPU, systeemimage, resolutie, Godot-versie,
  energiebeheer en belasting van de host. Nieuwe hardware krijgt een eigen
  gecontroleerde referentie via `--reference`. Houd de oude waarden intact.
- De runner bewaart per scenario de details en het proceslog. Vergelijk bij
  afwijkingen de intervallen van de tas en de zes spritereeksen ook op
  60 FPS. Werk dat verdeeld is over frames duurt bij 30 FPS langer.
  De langste blokkade en de tijd tot het laatste item meten verschillende
  aspecten van de gebruikerservaring.
- De vergelijker signaleert een stijging van meer dan 25% én 2 ms voor
  tijden en meer dan 10% én 8 MiB voor textures en procesgeheugen. Herhaal een uitschieter
  nog tweemaal onder dezelfde omstandigheden. Onderzoek een herhaald signaal
  voor integratie. Vervang de referentie alleen na beoordeling van de oorzaak.
- De duurproef draait dertig rondes van 45 seconden met 25 bewegende
  avatars en 15 seconden 2D-replay. Wissels en opruimen komen daar bovenop.
  `FIELD_READY` geeft milliseconden sinds de engine start inclusief voorbereiding.
  De camera beweegt over de stadskaart. NPC's, login en serververkeer ontbreken.
  Het begrensde histogram meet tussen engineframes. De p95 is de bovengrens
  van een klasse. Viewportmetingen bemonsteren elk vijftiende frame en
  rapporteren de mediaan van de rondemedianen en van de p95's per ronde.
  Ze omvatten alleen het renderen van de viewport.
- Herbekijk gemiddelde FPS onder 29,5, p95 boven de 34 ms-klasse, een
  PSS-steekproef vanaf 500 MiB, meer dan 32 MiB toename tussen de mediaan
  van monsters 11–20 en de laatste tien, achtergebleven nodes of meer dan
  8 MiB groei in statisch of texturegeheugen na opruimen van ronde 2 tot 30.
  Dit zijn lokale signaleringsgrenzen. Inspecteer ook de reeks per kaart en
  de haperingen boven 50 en 100 ms. PSS wordt ongeveer elke 30 seconden
  bemonsterd en kan kortere pieken missen. Tel GPU-textures, PSS en swap
  niet bij elkaar op.

## Praktijkproef met vrijwilligers

Zie [lokale sessiemeting en controle van de route](android-field-validation-2026-12-14.md)
voor de betekenis van de meetwaarden, de offline controle en de beperkingen.

Na afzonderlijke toestemming voor werving en distributie kan een vrijwilliger
met een 3–4 GB-toestel deze route volgen op een goedgekeurde testversie.
Gebruik de gewone app met een testaccount op de afgesproken testomgeving.
De offline diagnose-APK blijft op de emulator. Laat diagnostiek vrijwillig.

1. Noteer build, toestelmodel, RAM-klasse, Android-versie, accustand en of de
   lader aangesloten is. Begin met een afgekoeld toestel. Kies Performance,
   2D en 30 FPS. Controleer het advies en de opgeslagen keuzes na herstart.
2. Meet vanaf het aantikken tot de speler kan lopen. Noteer eerste start,
   volgende start en eventuele downloads apart. Kies in de wereld **Instellingen
   → Hulp → Lokale prestatietest → Test starten** en sluit de instellingen.
   Loop minimaal tien minuten
   door een drukke stad en wissel ten minste tien keer van kaart.
3. Speel tien minuten opeenvolgende 2D-gevechten. Let op haperingen bij de
   eerste aanval, wissels en terugkeer naar de wereld. Open in de laatste
   tien minuten PC, Pokédex, tas en instellingen telkens drie keer. Ga
   driemaal naar Home en terug, ook tijdens een gevecht.
4. Noteer per onderdeel FPS aan het begin en einde als die beschikbaar zijn,
   merkbare pauzes, warmtewaarschuwingen, afgebroken sessies, accustand en
   eventuele herstarts. Stop bij een warmtewaarschuwing. 3D is optioneel.
   Controleer bij een apart begeleid toestel met toestemming het proces-PSS.
5. Kies na minstens 30 actieve minuten **Test stoppen** in hetzelfde menu.
   Bekijk de meting vóór je de wereld verlaat. Met **Resultaten kopiëren**
   zet je de samenvatting op het klembord. Delen is vrijwillig.
   Deel alleen samengevatte waarden zonder spelersnaam, chat, apparaat-ID,
   accountinfo of ruwe logs. Vergelijk dezelfde route per apparaat en build.
   Pas na deze proef kan de speelbaarheid op echte goedkope toestellen worden
   beoordeeld. Een vrijwilliger hoeft geen extra meetsoftware te installeren.
