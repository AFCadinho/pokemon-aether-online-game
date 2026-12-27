# Android-toesteladvies · fase 6

## Spelerskeuze

Op het eerste inlogscherm na installatie of update verschijnt een korte
lokale test. Op een nieuwe installatie met weinig RAM of onbekende
hardware begint het spel al met Prestaties, 2D en 30 FPS. Bestaande
handmatige keuzes blijven staan totdat de speler het advies accepteert.

- **Advies gebruiken** kiest Automatisch met de getoonde modus, FPS-limiet en kwaliteit. De eerder opgeslagen losse waarden zijn via Handmatig terug
  te halen. Batterijbesparing blijft voorrang krijgen.
- **Zelf instellen** opent Beeld, ook tijdens de test. De huidige instellingen
  blijven gelden. Op builds met 3D blijft de aparte keuze voor de
  gevechtsmodus nodig als de speler die nog niet heeft gemaakt.
- **Instellingen → Beeld → Toestel opnieuw testen** start een nieuwe
  meting. Annuleren behoudt het eerdere advies en alle instellingen.
  Wie zwaardere instellingen kiest bij een advies voor Prestaties ziet
  een waarschuwing. Geen enkel profiel blokkeert spelonderdelen.
- Bij herstel van een onderbroken experimentele 3D-sessie zet de bestaande
  crashdetectie de weergave terug op 2D. Het opgeslagen advies wordt dan
  Prestaties, ook voor Automatisch. De speler kan later zelf opnieuw testen.
  Handmatige profielen en losse limieten blijven behouden. Een onderbroken
  sessie bewijst op zichzelf geen GPU-fout. De bestaande Android-controle
  op normale procesbeëindiging blijft van kracht. De test start niet over
  de herstelmelding heen.

De nieuwe velden in het lokale bestand `user://settings.json` zijn
`android_advice_seen`, `android_advice_tier`, `android_auto_preset` en
`android_auto_fps`. De reguliere client bewaart
geen ruwe testgegevens en verstuurt het advies niet. Bestaande instellingen
voor het delen van diagnostiek blijven onafhankelijk.

Spelers met een eerder automatisch 2D-advies voor Gebalanceerd of Kwaliteit
krijgen de proef opnieuw aangeboden. Prestaties blijft behouden omdat die
keuze ook uit crashherstel kan komen. Opnieuw testen kan altijd via Beeld.

## 3D-proef

Na de 2D-meting hieronder testen geschikte Android-builds twee aparte
renderpasses met 96 draaiende bollen, een lichtbron en de echte raster-,
MSAA- en schaduwinstellingen. Er zijn geen downloads nodig. De schermgrens
van 3,2 miljoen pixels vervalt voor deze proef omdat het raster begrensd is.
Prestaties slaat de proef over. Gebalanceerd begint op Laag en Kwaliteit op Gemiddeld. Hoog en Ultra blijven
handmatig beschikbaar gezien de eerdere S25-duurmetingen.

De eerste proef per niveau draait op 30 FPS. Na vijf opwarmframes
moeten 24 intervallen binnen twee seconden binnenkomen. De grenzen zijn
36 ms mediaan en 42 ms p95. Bij overschrijding volgt het volgende lagere
niveau. Als Laag ook faalt volgt 2D op 30 FPS. Laag gebruikt Gebalanceerd
op 30 FPS en Gemiddeld gebruikt Kwaliteit op 30 FPS.

Alleen na een geslaagde proef op Gemiddeld volgt een extra meting in
dezelfde scène op 60 FPS. De client slaat die stap over bij batterijbesparing,
warmte of een actieve prestatieverlaging. Na vijf opwarmframes moeten
48 intervallen binnen twee seconden binnenkomen. De mediaan mag maximaal
17,5 ms zijn, p95 maximaal 20,5 ms en het langste interval 33,334 ms.
Bij een mislukte of onvolledige meting blijft Gemiddeld op 30 FPS staan.
Deze grenzen zijn voorlopige keuzes voor de korte proef. Een echt gevecht
en warmte tijdens lange sessies vragen om afzonderlijke metingen.

Oudere automatische adviezen voor Gemiddeld behielden al 60 FPS na een
geslaagde 3D-proef op die snelheid. Bij het laden van zulke gegevens blijft
die limiet behouden. Gebalanceerd volgt 30 FPS. Losse handmatige FPS-keuzes
blijven gelden totdat de speler een nieuw advies accepteert.

## Beslisregels voor de 2D-meting

De grenzen zijn voorlopige veiligheidsmarges. De korte proef meet
frame-intervallen tijdens het tekenen van een raster van 384 vlakjes in de
interface. Dit geeft geen garantie over drukke steden, 3D of langdurig spelen.

| Signaal | Bovengrens voor het advies |
| --- | --- |
| Minder dan 5 GiB RAM of minder dan 512 MiB beschikbaar | Prestaties |
| GPU-familie, geheugen of schermformaat onbekend | Prestaties |
| Geen Vulkan Mobile met ETC2-sampling of Android API lager dan 28 | Prestaties |
| 5 tot 7 GiB RAM, 512 tot 1024 MiB beschikbaar, API 28–29 of meer dan 3,2 miljoen schermpixels | Gebalanceerd |
| Vanaf 7 GiB met voldoende ruimte en stabiele frames | Kwaliteit |

De laagste grens geldt. Ultra blijft handmatig beschikbaar. Als Godot geen
geheugencijfers levert, leest de client hoogstens vijf regels uit
`/proc/meminfo` voor MemTotal en MemAvailable. Bij het openen van de test
wordt de actuele situatie opnieuw bekeken. Het opgeslagen profiel wisselt
niet telkens bij een tijdelijke daling van het vrije geheugen.

Na vijf opwarmframes meet de proef 24 intervallen met een tijdslimiet van
twee seconden. Terugkeer uit de achtergrond begint een nieuwe reeks. Het
framebudget is 33,33 ms bij de tijdelijke limiet van 30 FPS.
Een onvolledige reeks, een mediaan boven 135% van het budget of een p95
boven het budget plus 18 ms geeft Prestaties. Boven 112% of bij een p95
boven het budget plus 8 ms wordt het advies maximaal Gebalanceerd.
Een begrensde proef op 30 FPS kan de haalbaarheid van 60 FPS niet aantonen.

## Reproduceren

Voer de gerichte controle uit in het toegewezen slot. Voor de losse
diagnostische APK geldt dezelfde procedure als bij de
[profieltest](android-profiles-2026-12-13.md#zelf-meten), met onderstaande
namen. Deze APK heeft geen internetpermissie en gebruikt een offline
inlogscherm. Alleen de testversie schrijft meetwaarden en schermafdrukken.

```sh
base=.worktrees/slot-b/frontend
ops/worktrees/slot-env slot-b -- godot --headless --path "$base" \
  --script res://tests/android_hardware_advice_check.gd

out="$base/.tmp/profiles/advice"
ops/worktrees/slot-env slot-b -- python3 "$base/tools/export_battle_entry_web_qa.py" \
  --suite android-advice --platform android --android-renderer mobile \
  --architecture x86_64 --emulator-frame-pacing-off --java /usr/lib/jvm/default \
  --sdk "$HOME/Android/Sdk" --output "$out"
serial=emulator-5592
package=com.pokeaether.advice.slot_b
adb -s "$serial" emu avd name
adb -s "$serial" install --no-incremental -r "$out/android-advice.apk"
adb -s "$serial" shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$package"
adb -s "$serial" logcat --pid="$(adb -s "$serial" shell pidof "$package" | tr -d '\r')" -s godot
# Stop logcat na BATTLE_ENTRY_WEB_QA_COMPLETE met resultaatcode 0.
adb -s "$serial" exec-out run-as "$package" cat files/android-advice-details.json > "$out/result.json"
adb -s "$serial" shell am force-stop "$package"
```

## Controle op 13 december 2026

De offline APK draaide op de x86_64-emulator met Android 13 (API 33),
twee virtuele kernen, 1280 × 720, Vulkan Mobile en ETC2. De client zag
1966 MiB RAM waarvan 351 MiB beschikbaar. Beide metingen van 24 intervallen
adviseerden Prestaties, 2D en 30 FPS.

| Test | Bestaande limiet | Mediaan | P95 |
| --- | ---: | ---: | ---: |
| Inlogscherm met bestaande instellingen | 60 FPS | 16,67 ms | 16,72 ms |
| Hertest vanuit Beeld | 30 FPS | 33,33 ms | 33,49 ms |

De emulator gebruikte de RTX 3070 Laptop GPU van de host met Android
frame pacing uitgeschakeld. Deze resultaten controleren de werking van de
keuze en de tijdmeting. Voor een uitspraak over stabiele 30 FPS bij 3–4 GB
RAM blijft een duurtest op fysieke hardware nodig. De hersteltest simuleert
de bestaande herstelvlag zonder een echte drivercrash te veroorzaken.
