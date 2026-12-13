# Android, fase 7 — lange speelsessies

## Gedrag

- Zonder focus of tijdens pauze vraagt de client maximaal 10 FPS aan en stopt
  de lokale meting. Pas na hervatten én terugkeer van de focus gaat de limiet
  terug. Android kan het renderen zelf helemaal stilleggen. De game verandert
  geen netwerkklok, gevechtstiming of physics-instelling.
- Batterijbesparing in de game blijft het lichte profiel en 30 FPS gebruiken.
  Na 60 seconden stilstaan zonder invoer in de wereld geldt 15 FPS. Met alleen
  automatisch aanpassen daalt een limiet van 60 naar 30 FPS. Invoer herstelt
  de limiet direct. Beweging en wisselingen tussen wereld, menu, laadscherm
  en gevecht worden tweemaal per seconde gecontroleerd.
- **Automatisch kwaliteit aanpassen** staat standaard uit. Deze lokale keuze
  staat los van diagnostiek. Zonder deze optie vraagt de regeling geen
  Android-energiestatus op en houdt ze geen frametijden bij.
- Elke vijf seconden in de voorgrond leest de regeling de Android-spaarstand
  en vanaf API 29 de [warmtestatus van PowerManager](https://developer.android.com/reference/android/os/PowerManager#getCurrentThermalStatus()).
  Dit is een ernstniveau. Tweemaal achtereen SEVERE of eenmaal CRITICAL of
  hoger activeert een limiet van 30 FPS en lichtere weergave. Na twaalf
  opeenvolgende metingen onder SEVERE vervalt de warmtebeperking. Ontbrekende
  sensordata activeert geen beperking en houdt een oude beperking niet vast.
  De Android-spaarstand gebruikt dezelfde limiet zolang de stand actief is.
- De client beoordeelt vensters van vijf seconden in de wereld en in gevechten.
  Drie opeenvolgende vensters onder 80% van het doel met minstens een kwart
  van de frames boven 120% van de tijd per frame verlagen alleen de visuele
  belasting. Voor herstel moeten twaalf vensters achtereen minstens 95% van
  het doel halen met minder dan 10% late frames. Een lange onderbreking,
  wisseling van spelonderdeel of inactiviteit onderbreekt de reeks.
- Tijdens een verlaging gebruiken weer, decoratief licht, terreineffecten en
  andere spelers de bestaande lichte weergave. De 3D-viewport wordt na de
  profielgrens op 80% per as gerenderd, circa 36% minder pixels. De interface
  behoudt haar afmetingen. Er worden geen modellen of arena’s gewisseld.
  Profiel, spelmodus en handmatige keuzes blijven bewaard. Bij meerdere
  oorzaken keert de volledige weergave pas terug als alle oorzaken weg zijn.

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
