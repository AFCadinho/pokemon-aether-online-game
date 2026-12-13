# Android — haperingen bij grote inventarissen, kaartwissels en gevechten

## Meetopstelling

De oude build van `bdbdccfb1` en de nieuwe build draaien na elkaar op dezelfde
al opgestarte Android 13-emulator. De offline debug-APK gebruikt Godot 4.6.2,
de Mobile-renderer met Vulkan en voor deze emulator uitgeschakelde frame pacing.
De emulator heeft twee virtuele x86_64-kernen, 2 GiB RAM en 1280 × 720 pixels.
De grafische kaart is de RTX 3070 Laptop van de host. De getallen zijn indicatief.
Ze voorspellen geen stabiele framerate op een goedkope ARM-telefoon.

## Resultaten

De tabel toont medianen in milliseconden. De eerste toevoeging aan de cache
is één meting per build. Bij pieken nemen we per
herhaling het langste interval en daarna de mediaan van die pieken.

| Onderdeel | Oud | Nieuw |
| --- | ---: | ---: |
| Tas, langste interval | 558,8 | 48,3 |
| Tas, eerste 15 items | 558,8 | 49,0 |
| Tas, alle 120 items | 558,8 | 486,5 |
| Cerulean, dieptesortering | 28,2 | 27,7 |
| Pewter, dieptesortering | 49,5 | 38,8 |
| Gevechtsscène toevoegen | 125,1 | 84,1 |
| Gevecht inclusief Poké Ball-afbeelding | 125,1 | 84,1 |
| Cache, eerste toevoeging | 10,5 | 12,4 |
| Cache, volgende elf toevoegingen | 10,8 | 1,7 |
| Vier sprites, langste interval | 37,3 | 25,5 |
| Vier sprites, totale tijd | 37,3 | 55,6 |

De langste intervallen voor de tas waren 610, 559 en 490 ms vóór de
wijziging en 48, 48 en 49 ms erna. De nieuwe versie verdeelde het werk
over 28, 23 en 23 frames. In de oude versie verschenen alle items in één
keer, was de Poké Ball-afbeelding bij het toevoegen van de scène al geladen
en kostten vier sprites samen één frame. Daar valt de tijd tot voltooiing
dus samen met het gemeten interval.

Bij het eerste gevecht daalde de tijd voor de scène van 170 naar 133 ms.
De Poké Ball-afbeelding was na 189 ms beschikbaar, 19 ms later dan voorheen.
Bij de twee volgende gevechten was ze al klaar zodra de scène was toegevoegd.
Bij vier gelijktijdige sprites kostte de volledige groep circa 18 ms extra
terwijl het langste interval ongeveer 12 ms korter werd.

De grootste winst voor spelers zit in eerder kunnen reageren tijdens de
opbouw van de tas. In Cerulean valt het verschil binnen de spreiding van de
metingen. De eerste toevoeging aan de cache blijft afhankelijk van het
aantal bestanden op schijf. De gevechtsscène vraagt nog steeds meer dan
de 33,3 ms die bij 30 fps beschikbaar zijn. Meet op een fysiek toestel
vooral de eerste gevechtsstart, een zeer volle cache en het wisselen van
filters tijdens het laden van de tas.

## Methode

- **Tas** — Een raster met vijf kolommen in de actieve scène krijgt 120 items
  met lokale iconen. De test gebruikt de echte opbouwfunctie met een los
  UI-paneel. De eerste meting begint met een leeg raster. Daarna wordt het
  raster twee keer geleegd en opnieuw gevuld. We meten de tijd tussen
  opeenvolgende `process_frame`-signalen vanaf de aanroep tot de laatste kaart.
  Bij de oude versie valt alle opbouw in één interval. Bij de nieuwe versie
  zijn de eerste items al te selecteren terwijl de rest wordt toegevoegd.
  Het zachte budget van 6 ms of maximaal tien items per stap geldt voor de
  aanmaak. Een enkel icoon, opruimen, layout en tekenen kunnen extra tijd kosten.
- **Kaarten** — Per stad meten we driemaal de dieptesortering van een nieuwe
  instantie van de vooraf geladen kaart. Dezelfde tegels worden voor bomen
  en objecten maar één keer uit de afbeelding gelezen per structuurlaag.
  Laden van de scène, netwerktijd, overgangseffecten en tekenen vallen buiten
  deze meting.
- **Gevecht** — Drie keer de vooraf geladen 2D-gevechtsscène aanmaken en aan
  de actieve scène toevoegen. In de nieuwe versie meten we ook afzonderlijk
  wanneer de gedeelde afbeelding voor Poké Balls gereed is. Een onmiddellijke
  worp wacht op de afbeelding en kan tijdens die wachttijd worden geannuleerd.
  De test bevat geen serververkeer of volledige openingsanimatie.
- **Cache** — Een tijdelijke map met 192 bestanden van vier bytes en hun
  controlebestanden wordt heropend. Bij twaalf toevoegingen meten we alleen
  `commit`. De eerste toevoeging bouwt de index op. De rest hergebruikt de
  index. Bestandsgrootte en SHA-256 worden nog steeds gecontroleerd. De
  proef meet vooral administratieve kosten en zegt weinig over grote downloads.
- **Sprites** — Zes groepen van vier gelijktijdige verzoeken om animaties
  van dezelfde 24 Pokémon. De invoer is vooraf in het geheugen gezet.
  Per groep meten we het langste frame-interval en de nieuwe test meet ook de
  totale tijd. Een frame verwerkt hoogstens één nieuwe afbeelding per service.
  De laatste animatie kan daardoor later beschikbaar zijn.

## Reproduceren

Voer dit uit vanuit de werkruimte met het toegewezen slot en de eigen
emulator. Pas slot, poort en installatiepaden aan de lokale omgeving aan.
De export gebruikt een afzonderlijk testpakket zonder internetpermissie.

```sh
base=.worktrees/slot-b/frontend
out="$base/.tmp/stalls/final"
ops/worktrees/slot-env slot-b -- python3 "$base/tools/export_battle_entry_web_qa.py" \
  --suite android-stalls --platform android --android-renderer mobile \
  --architecture x86_64 --emulator-frame-pacing-off --java /usr/lib/jvm/default \
  --sdk "$HOME/Android/Sdk" --output "$out"
serial=emulator-5592
package=com.pokeaether.stalls.slot_b
adb -s "$serial" emu avd name
adb -s "$serial" install --no-incremental -r "$out/android-stalls.apk"
adb -s "$serial" shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$package"
adb -s "$serial" logcat --pid="$(adb -s "$serial" shell pidof "$package" | tr -d '\r')" -s godot
# Stop logcat na BATTLE_ENTRY_WEB_QA_COMPLETE met resultaatcode 0.
adb -s "$serial" exec-out run-as "$package" cat files/android-stalls-details.json > "$out/result.json"
adb -s "$serial" shell am force-stop "$package"
```

Dezelfde proef werkt lokaal met de Android-instellingen voor het raster en
de spriteverwerking. De desktopversie laadt de Poké Ball-afbeelding synchroon.

```sh
ops/worktrees/slot-env slot-b -- godot --rendering-method mobile --rendering-driver vulkan \
  --resolution 1280x720 --minimized --path "$base" --script res://tests/android_frame_stall_check.gd
```
