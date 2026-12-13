# Android op drukke kaarten — 13 december 2026

## Meting

De test opent Cerulean met de kaartweergave en de terreinsortering. NPC's,
uitgangen en encounters zijn weggelaten. Een lokale test stuurt groepen van
10, 25, 50 en 100 andere spelers door de echte visuele wachtrij van World.
Alle spelers staan stil of lopen tegelijk afwisselend een tegel naar rechts
en links. Ze gebruiken dezelfde basisavatar zonder rijdier of volger.

Na twee opwarmrondes per groep volgen twintig meetrondes per scenario.
De proef controleert na iedere ronde het aantal avatars en hun eindposities.
De tests gebruiken vaste tijdstappen van 1/30 seconde en valideren voor
iedere avatar of de stap van 0,22 seconde na zeven updates klaar is.

- **Ronde** meet de verstreken tijd voor het in de wachtrij zetten en verwerken
  van één update per speler. De proef leegt de wachtrij met opeenvolgende
  aanroepen zonder tussenliggende wachttijd. In de game wordt dit werk over
  frames verdeeld met een zacht budget van 2 ms en maximaal 32 updates per
  frame. Een lopende bewerking mag dat budget overschrijden.
- **Beweging** meet alleen de gezamenlijke tijd van de expliciete
  `_process`-aanroepen van alle avatars tijdens een stap. Er zijn 140
  metingen per groep. Het tekenen, de fysieke simulatie, verwerking van
  netwerkaanvragen en afzonderlijke animatiesignalen vallen daarbuiten.
- De tijd om nieuwe avatars te plaatsen staat apart in `spawn_drain_us`.
  Er is één binnenkomst per groepsgrootte per run. Laden van de kaart zelf
  valt buiten deze tijd.

## Resultaten

De meting gebruikt een aparte debug-APK zonder internetpermissie op Android 13
x86_64 met twee virtuele kernen, 2 GiB RAM, 1280 × 720, de Mobile-renderer en
de RTX 3070 Laptop van de host. Frame pacing is voor de emulator uitgeschakeld.
Dezelfde testcode staat in de nulmeting (`939d57c49`) en de nameting (`93e6b6814`).

De tabel geeft medianen in milliseconden voor de twee direct na elkaar
uitgevoerde builds. Bij de start van de oude build was de emulator net
opgestart. Vooral bij tien spelers varieerden de tijden. Lees de kleine
groepen als indicatie.

| Spelers | Ronde stil voor → na | Ronde lopend voor → na | Beweging voor → na |
| ---: | ---: | ---: | ---: |
| 10 | 4,52 → 1,20 | 14,92 → 3,37 | 1,46 → 0,20 |
| 25 | 5,40 → 2,78 | 22,46 → 7,48 | 2,43 → 0,33 |
| 50 | 14,77 → 4,95 | 44,52 → 14,52 | 4,36 → 0,55 |
| 100 | 29,13 → 10,50 | 112,14 → 28,94 | 8,51 → 1,02 |

Bij 100 lopende spelers daalde het 95e percentiel voor de beweging van
10,36 naar 1,81 ms. Voor een ronde daalde het van 153,87 naar 33,30 ms.
Het mediane aantal aanroepen om de wachtrij te legen daalde van 44 naar
13. Het plaatsen van 100 nieuwe avatars kostte samen 906 en 445 ms aan
wachtrijwerk. Bij 100 stilstaande spelers bleef de reguliere update
ongeveer gelijk (1,02 en 1,06 ms). De winst bij stilstand zit vooral in
de verwerking van berichten.

De overige twee runs bevestigen de orde van grootte bij 100 spelers.
De oude build kwam uit op 106,73 ms voor een ronde met lopende spelers en
8,71 ms voor de beweging. De nieuwe build kwam uit op 30,73 en 1,11 ms.
De host had wisselende geheugendruk. Vooral de tijd voor de eerste tien
nieuwe spelers schommelde sterk, ook binnen dezelfde build. Trek daaruit
geen conclusie over de laadtijd van de eerste kaart.

De verschillen zeggen iets over de hoeveelheid scriptwerk. De werkelijke
frametijd op een fysiek instaptoestel blijft open. Bij veel gelijktijdige
updates kan een nieuwe positie in de wachtrij een oudere vervangen.
Deze test meet geen netwerkvertraging of aantal overgeslagen tussenposities.

## Wijzigingen en controles

- De client past de zichtbaarheid en klikbaarheid aan bij een nieuwe speler,
  een andere kaart of een gewijzigde instelling. Een bewegingsbericht voor
  één speler doorloopt daardoor niet meer de hele groep.
- Bij binnenkomst gebruikt de avatar de weergave en naamplaat uit zijn eigen
  tijdelijke spelersscène direct. Herhaalde berichten behouden de bestaande
  naamplaat zolang naam, rol, badge en gilde-embleem gelijk blijven.
- Elke speler heeft een eigen afspeelsnelheid. De kleding volgt de
  animatiebeelden van het lichaam. Rijdieren behouden hun eigen synchronisatie.
- Spelers delen de verwijzingen naar de traplagen tot de scèneboom verandert.
  De tegeldata worden per stap gelezen. De tests controleren ook verwijderde
  lagen en gewijzigde markeringen met een losse testkaart.

## Herhalen

Gebruik een toegewezen slot met de lokale assets. De voorbeeldopdrachten
gaan uit van slot-b en een eigen emulator op poort 5592. Controleer dat
de apparaatnaam klopt. Kies een nieuwe uitvoermap per build.

```sh
base=.worktrees/slot-b/frontend
out="$base/.tmp/crowds/repeat"
ops/worktrees/slot-env slot-b -- python3 "$base/tools/export_battle_entry_web_qa.py" \
  --suite android-crowd --platform android --android-renderer mobile \
  --architecture x86_64 --emulator-frame-pacing-off --java /usr/lib/jvm/default \
  --sdk "$HOME/Android/Sdk" --output "$out"
serial=emulator-5592
package=com.pokeaether.crowd.slot_b
adb -s "$serial" emu avd name
adb -s "$serial" install --no-incremental -r "$out/android-crowd.apk"
adb -s "$serial" shell am force-stop "$package"
adb -s "$serial" shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$package"
adb -s "$serial" logcat --pid="$(adb -s "$serial" shell pidof "$package" | tr -d '\r')" -s godot
# Stop logcat na BATTLE_ENTRY_WEB_QA_COMPLETE met resultaatcode 0.
adb -s "$serial" exec-out run-as "$package" cat files/android-crowd-details.json > "$out/result.json"
```

## Vervolg

Meet bij echte kaartwissels met verschillende outfits, rijdieren en volgers
hoe lang het duurt tot de laatste avatar zichtbaar is. Meet daarbij de
volledige frametijd en het verschil tussen de laatst ontvangen en de laatst
getoonde positie. Ook na deze verbetering is 13 keer de wachtrij verwerken
bij een gelijktijdige update van 100 lopende spelers veel werk.

## Desktopcontrole

Dezelfde proef kan lokaal met de Mobile-renderer draaien.

```sh
ops/worktrees/slot-env slot-b -- godot --rendering-method mobile --rendering-driver vulkan \
  --resolution 1280x720 --minimized --path "$base" --script res://tests/android_crowd_benchmark_check.gd
```
