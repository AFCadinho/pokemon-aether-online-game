# Android-profielen — 13 december 2026

## Instellingen

Open **Instellingen → Beeld → Grafisch profiel**. Handmatig behoudt de
eerdere instellingen. Automatisch volgt het
[lokale toesteladvies](android-advice-2026-12-13.md). Je kunt ook direct een van de vier profielen kiezen.

| Profiel | FPS-limiet | Advies voor gevechten | 3D-kwaliteit | Spritecache | Weer buiten | Lichtstraal | Deeltjes in 2D-gevechten |
| --- | ---: | --- | --- | ---: | ---: | ---: | ---: |
| Prestaties | 30 | 2D | Laag | 24 MiB | 25% | 55% | 25% |
| Gebalanceerd | 30 | 2D of 3D | Laag | 40 MiB | 55% | 80% | 55% |
| Kwaliteit | 60 | 3D indien beschikbaar | Gemiddeld | 64 MiB | 100% | 100% | 80% |
| Ultra | 60 | 3D indien beschikbaar | Ultra | 64 MiB | 100% | 100% | 100% |

- De tabel geeft de standaardlimieten voor direct gekozen profielen.
  Automatisch kiest bij Kwaliteit 30 FPS, tenzij de aanvullende 3D-proef
  op Gemiddeld ook bij 60 FPS slaagt.
- Het fysieke werkgeheugen begrenst het advies. Onder 5 GiB is dat
  Prestaties, van 5 tot 7 GiB maximaal Gebalanceerd en vanaf 7 GiB maximaal
  Kwaliteit. Hardwarekenmerken en de korte 2D-test kunnen dit verlagen.
  Ultra blijft handmatig te kiezen.
- Het spel bewaart het profiel, de batterijstand en de losse keuzes lokaal
  in `user://settings.json`. Een expliciete FPS- of 3D-keuze binnen een
  profiel blijft ook bij het wisselen van profiel gelden. Kies **Volg profiel**
  om de standaardwaarde weer te gebruiken. Handmatig gebruikt de laatst
  opgeslagen losse instellingen.
- Batterijbesparing past tijdelijk Prestaties toe met 30 FPS en lage
  3D-kwaliteit. Uitzetten herstelt het profiel en de losse keuzes.
  De FPS-limiet geldt meteen. De 3D-kwaliteit gaat in bij het volgende
  gevecht. Een actieve arena blijft behouden.
- 2D en 3D blijven een afzonderlijke keuze. Het profiel verandert de
  beschikbaarheid van 3D, spelregels, tekstgrootte, pixelart en de ingestelde
  zichtbaarheid van andere spelers niet. Uitgeschakelde effecten blijven uit.
- Op Prestaties en Gebalanceerd blijven loopbewegingen van andere spelers
  bijgewerkt. Buiten het camerabeeld plus een marge van respectievelijk
  192 en 320 wereldeenheden pauzeren hun animaties en volgers. Bij terugkeer
  neemt de volger zijn positie weer in. De lokale speler blijft actief.
- Buiten daalt de dichtheid van regen en sneeuw inclusief de grondeffecten.
  Het bereik van decoratieve lampen wordt kleiner. Dag en nacht, grotzicht
  en Flash blijven intact. Deeltjes van turbo-rijdieren en de terreindecoratie
  in gevechten volgen het profiel. Prestaties tekent glinsteringen en
  terreindecoratie minder vaak. De animatietijd zelf blijft doorlopen.
- De cachelimiet betreft herbruikbare, gedecodeerde sprites. Bij een lagere
  limiet verdwijnen de minst recent gebruikte afbeeldingen eerst. In beeld
  gebruikte afbeeldingen blijven via de actieve animatie beschikbaar.


## Meting op de emulator

De offline debug-APK gebruikt Godot 4.6.2 op Android 13 met twee virtuele
x86_64-kernen, 2 GiB RAM en 1280 × 720 pixels. De host levert de RTX 3070
Laptop GPU. Ultra is de referentie met de oorspronkelijke visuele kwaliteit.
De test wisselt binnen één sessie van Ultra naar Kwaliteit, Gebalanceerd en
Prestaties en daarna terug naar Ultra. De test las 1966 MiB uit en adviseerde Prestaties.

| Profiel | Regen buiten | Regen in gevecht | Punten terrein | Gepauzeerde avatars | Mediaan µs | P95 µs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Ultra | 560 | 980 | 21 | 0 | 357 | 470 |
| Kwaliteit | 560 | 784 | 17 | 0 | 354 | 627 |
| Gebalanceerd | 308 | 539 | 11 | 24 | 314 | 448 |
| Prestaties | 140 | 245 | 7 | 24 | 324 | 446 |

De regenkolommen tonen het ingestelde aantal deeltjes per emitter.
De twee tijdkolommen meten samen de expliciete `_process`-aanroepen voor
32 stilstaande avatars, waarvan 24 ruim buiten beeld staan. Per profiel
zijn na vijf opwarmstappen dertig stappen van 1/30 seconde gemeten.
Na de meting voltooit een speler buiten beeld een loopstap en keert
in beeld terug. De test controleert de eindpositie en het hervatten van
de visuele verwerking van de speler en de volger.

De test controleert ook het laden van oude instellingen, de afzonderlijke
FPS- en 3D-keuzes, vier talen, batterijbesparing, herstel van Ultra en het
verkleinen van de cache met gesimuleerde afbeeldingen. Deze korte proef
meet geen volledige frametijden, batterijverbruik of temperatuur. Bevestig
30 fps en de geheugen- en stabiliteitsdoelen in een langere sessie op een
fysiek toestel.

## Zelf meten

Gebruik het toegewezen slot en de eigen emulator. De proef gebruikt een
afzonderlijk testpakket zonder internetpermissie. Op de desktop activeert
de test alleen voor dat proces de Android-instellingen. De aanvullende timing
op de emulator draait met Vulkan, de Mobile-renderer en uitgeschakelde
frame pacing. De reguliere Android-build behoudt zijn eigen frame pacing.

```sh
base=.worktrees/slot-b/frontend
ops/worktrees/slot-env slot-b -- godot --headless --path "$base" \
  --script res://tests/android_profile_check.gd

out="$base/.tmp/profiles/device"
ops/worktrees/slot-env slot-b -- python3 "$base/tools/export_battle_entry_web_qa.py" \
  --suite android-profiles --platform android --android-renderer mobile \
  --architecture x86_64 --emulator-frame-pacing-off --java /usr/lib/jvm/default \
  --sdk "$HOME/Android/Sdk" --output "$out"
serial=emulator-5592
package=com.pokeaether.profiles.slot_b
adb -s "$serial" emu avd name
adb -s "$serial" install --no-incremental -r "$out/android-profiles.apk"
adb -s "$serial" shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$package"
adb -s "$serial" logcat --pid="$(adb -s "$serial" shell pidof "$package" | tr -d '\r')" -s godot
# Stop logcat na BATTLE_ENTRY_WEB_QA_COMPLETE met resultaatcode 0.
adb -s "$serial" exec-out run-as "$package" cat files/android-profiles-details.json > "$out/result.json"
adb -s "$serial" exec-out run-as "$package" cat files/android-profiles-menu.png > "$out/menu.png"
adb -s "$serial" shell am force-stop "$package"
```
