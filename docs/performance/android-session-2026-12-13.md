# Android, fase 7 — lange speelsessies

## Gedrag

- Zonder focus of tijdens pauze vraagt de client maximaal 10 FPS aan en stopt
  de lokale meting. Pas na hervatten én terugkeer van de focus gaat de limiet
  terug. Android kan het renderen zelf helemaal stilleggen. De game verandert
  geen netwerkklok, gevechtstiming of physics-instelling.
- Batterijbesparing in de game blijft het lichte profiel en 30 FPS gebruiken.
  Na 60 seconden stilstaan zonder invoer in de wereld geldt 15 FPS. Automatisch aanpassen
  gebruikt ook 15 FPS bij inactiviteit. Menu’s gebruiken maximaal 30 FPS
  en na 60 seconden zonder invoer 15 FPS. Invoer herstelt
  de limiet direct. Beweging en wisselingen tussen wereld, menu, laadscherm
  en gevecht worden tweemaal per seconde gecontroleerd.
- **Automatisch kwaliteit aanpassen** staat standaard aan bij Automatisch.
  Oude clients bewaarden ook zonder gebruikerskeuze de waarde uit. Die
  waarde volgt nu het profiel. Een eerdere aan-keuze en alle nieuwe expliciete
  keuzes blijven behouden. Deze lokale keuze
  staat los van diagnostiek. Zonder deze optie vraagt de regeling geen
  Android-energiestatus op en houdt ze geen frametijden bij.
- Elke vijf seconden in de voorgrond leest de regeling de Android-spaarstand
  en vanaf API 29 de [warmtestatus van PowerManager](https://developer.android.com/reference/android/os/PowerManager#getCurrentThermalStatus()).
  LIGHT verlaagt effecten en gebruikt 90% van de 3D-resolutie per as.
  MODERATE gebruikt 80% per as. Pas na zeven opeenvolgende metingen
  vanaf MODERATE (circa 30 seconden) volgt een limiet van 30 FPS.
  De Android-spaarstand begrenst direct op 30 FPS.
  Na twee keer SEVERE of direct bij CRITICAL geldt 30 FPS met een grens
  van 480 pixels op de korte zijde en starten nieuwe gevechten op Laag.
  Na 36 opeenvolgende lagere metingen herstelt één niveau. Een ontbrekend
  signaal telt mee voor herstel. Een lopend gevecht behoudt de ingeladen arena.
- De client beoordeelt vensters van vijf seconden in de wereld en in gevechten.
  Drie opeenvolgende vensters onder 90% van het doel met minstens een vijfde
  van de frames boven 120% van de tijd per frame verlagen alleen de visuele
  belasting. Voor herstel moeten 36 vensters achtereen minstens 95% van
  het doel halen met minder dan 10% late frames. Een lange onderbreking,
  focusverlies of inactiviteit onderbreekt de reeks. Bij een ander
  spelonderdeel vervalt het lopende venster. Goede vensters blijven meetellen.
- Tijdens een verlaging gebruiken weer, decoratief licht, terreineffecten en
  andere spelers de bestaande lichte weergave. Bij matige warmte, de Android-spaarstand
  of aanhoudende vertraging wordt de 3D-viewport na de
  profielgrens op 80% per as gerenderd, circa 36% minder pixels. De interface
  behoudt haar afmetingen. Er worden geen modellen of arena’s gewisseld.
  Profiel, spelmodus en handmatige keuzes blijven bewaard. Bij meerdere
  oorzaken keert de volledige weergave pas terug als alle oorzaken weg zijn.

## Volgende sessie

Bij Automatisch met 60 FPS en zonder losse kwaliteits- of FPS-keuze tellen
alleen vensters tijdens zichtbare 3D-gevechten mee voor de volgende sessie.
Na 24 belaste vensters (minstens twee minuten met vertraging of gemeten
warmtestatus vanaf MODERATE) bewaart de client een leeg lokaal bestand
`user://android_battle_budget_v1`. Zolang het bestaat is de bovengrens
90% per as. Actieve beperkingen bij meer warmte blijven voorgaan. Na 36
stabiele gevechtsvensters zonder andere beperking vervalt het bestand.
Android-spaarstand, menu's en 2D tellen niet mee. De client bewaart geen
meetgeschiedenis of toestelgegevens voor deze functie.

## Controle op 26 december 2026

Op een aangesloten Galaxy S25 Ultra (SM-S938B, Adreno 830, Android API 37,
2340×1080) zijn de afzonderlijke offline ARM64-tests voor advies en sessies
uitgevoerd met Vulkan Mobile. Beide eindigden zonder testfouten.

- Zowel bij 60 als bij 30 FPS als oorspronkelijke limiet koos de proef
  3D Gemiddeld met profiel Kwaliteit en een doellimiet van 60 FPS.
- Android meldde bij aanvang warmtestatus 0. De test simuleerde de andere
  niveaus lokaal. De testviewport ging van 1600×900 naar 1280×720 en
  853×480 en herstelde daarna naar 1600×900.
- Bij een stilstaande testspeler met batterijbesparing was de ingestelde
  limiet na 75 seconden 15 FPS. De eerste vier metingen waren 30 FPS.
- De aanvullende controles voor menuvensters in de wereld, verborgen
  animaties en de hoeveelheid 3D-regen zijn lokaal uitgevoerd.
  Deze korte test meet geen temperatuurverschil bij langdurig spelen.

## Controle op 13 december 2026

De offline proef gebruikt een stilstaande testspeler, een echte
instellingenpagina, de weercontroller en een lege 3D-viewport. Geen login,
serververbinding, volledige map of 3D-modelpakketten. De versnelde test
verwerkt 108.000 intervallen van 16.667 microseconden, ruim 30 minuten
gesimuleerde frametijd. De tellers bleven begrensd. Op de emulator nam
het door Godot gemelde statische geheugen tijdens die lus met 340 bytes toe.
Die waarde is procesbreed en kan ook door achtergrondladers veranderen.
Daarom controleert de proef de grenzen van de tellers afzonderlijk.

Android 13, x86_64, 2 GiB RAM, 2 virtuele CPU’s, 1280 × 720, Vulkan Mobile
met SwiftShader en uitgeschakelde frame pacing in de debug-APK.

| Proef | Resultaat |
|---|---|
| Gesimuleerde kritieke hitte en uitschakelen van de optie | 534 × 300 → 427 × 240 → 534 × 300, UI bleef 640 × 360 ontwerp-eenheden |
| Regen tijdens tijdelijke verlaging en na herstel | 560 → 140 → 560 deeltjes |
| 75 seconden stilstand met batterijbesparing | Limiet bij 45 s was 30 FPS, bij 75 s was die 15 FPS |
| Zeven metingen van Android TOTAL PSS, circa 10 s uit elkaar | 531, 495, 492, 492, 488, 488 en 488 MiB |

Beide runs eindigden met nul fouten. De eerste las warmtestatus 0 uit, de
tweede de via Android gesimuleerde status 3. Tijdens de tweede run is de app
via Home naar de achtergrond gestuurd en na drie seconden hervat. Dezelfde
proces-ID bleef actief. Beide runs gebruikten tijdens de stilstandsmeting ook
de batterijstand van de game. De afzonderlijke drempels voor hitte en herstel
zijn met gecontroleerde meetreeksen getest.

De laatste drie PSS-metingen bevatten elk circa 274 MiB swap-PSS. De
emulator stond dus onder geheugendruk. Deze korte reeks geeft geen bewijs
dat een actieve 2D-sessie onder 500 MiB blijft. Een duurtest van minstens
30 echte minuten met mapwissels, spelers en gevechten op fysieke hardware
blijft nodig voor FPS, geheugen, accuverbruik en thermische stabiliteit.

## Herhalen

Voer vanuit de gamewerkruimte het volgende uit in het toegewezen slot.
Vervang slot-b als de taak elders staat.

```sh
base=.worktrees/slot-b/frontend
ops/worktrees/slot-env slot-b -- godot --headless --path "$base" \
  --script res://tests/android_session_check.gd
ops/worktrees/slot-env slot-b -- python3 "$base/tools/export_battle_entry_web_qa.py" \
  --suite android-session --platform android --android-renderer mobile \
  --architecture x86_64 --emulator-frame-pacing-off --java /usr/lib/jvm/default \
  --sdk "$HOME/Android/Sdk" --output "$base/.tmp/profiles/session-test"
```

Installeer android-session.apk op de geïsoleerde testemulator. Het pakket
voor slot-b heet `com.pokeaether.sessiontest.slot_b`. Meet vanaf SESSION_LIVE
met `adb -s SERIAL shell dumpsys meminfo PAKKET`. Controleer in logcat
SESSION_SAMPLE en de eindcode 0 voor android_session_check.gd. De details
staan ook in `user://android-session-details.json`. Voor een tweede meting
kan de eigen testemulator een ernstige warmtestatus simuleren via
`adb -s SERIAL shell cmd thermalservice override-status 3`. Herstel direct
na die proef met `adb -s SERIAL shell cmd thermalservice reset`.
