# Android-geheugen bij 2D-gevechten — 13 december 2026

## Uitkomst

In een verse 2D-sessie daalde het door Godot gemelde texturegeheugen na het
laden van het wereldscript met 69,09 MiB. Na het verwerken van 96 verschillende
animaties was het verschil 223,91 MiB (54,6%). Dit zijn momentopnamen van
`Performance.RENDER_TEXTURE_MEM_USED`. Het totale procesgeheugen, piekgebruik,
framerate en de kans op een crash zijn hiermee nog niet vastgesteld.

| Meetpunt | Voor (MiB) | Na (MiB) |
| --- | ---: | ---: |
| Start van de test | 51,34 | 51,34 |
| Wereldscript geladen | 190,56 | 121,47 |
| Gevechtsscène in 2D, elk van drie keer | 208,31 | 139,22 |
| Na verwijderen derde gevechtsscène | 194,25 | 125,16 |
| 32 spritesheets verwerkt | 276,79 | 192,00 |
| 64 spritesheets verwerkt | 336,79 | 192,52 |
| 96 spritesheets verwerkt | 410,06 | 186,15 |

De nulmeting gebruikte `be9a0e960` op basis van `23ca8132c`. De nameting gebruikte
de wijzigingen uit `28352a850` en `3af561c29` vóór integratie met latere
camerawijzigingen. De desktopcontrole voor een 3D-podium buiten de scèneboom
is na de APK-meting toegevoegd. Bij de nulmeting leverde de offline iconencatalogus
een JSON-fout op. De tweede test gebruikt een lege lokale catalogus. Beide runs
voltooiden alle meetpunten met dezelfde sprite-ID's en 324 vindbare aanvalsafbeeldingen.

## Wat veranderde

- De 2D-route laadde voorheen alle 324 afbeeldingen voor 3D-aanvallen via
  scriptdependencies. Na de wijziging waren er nul geladen. Bij 2,5D en 3D
  wordt de groep effecten tijdens de voorbereiding geladen. Bij terugschakelen
  naar 2D laat het podium de referentie los. Godot hield de resources in een
  aparte desktopproef daarna nog gecachet. De besparing geldt dus voor een
  verse 2D-sessie.
- De Android-cache voor gedecodeerde sprites houdt maximaal 96 items en
  naar schatting 64 MiB RGBA-data vast. Per atlas telt breedte × hoogte × 4
  één keer mee. Na 96 sheets bleven 28 items (55,73 MiB) over, voorheen 96
  (199,36 MiB). Deze schatting zit deels in het gemeten texturegeheugen en
  mag daar niet bij worden opgeteld. De grens geldt alleen voor de cache.
- Minst recent gebruikte animaties verdwijnen eerst. Een geheugenwaarschuwing
  leegt de cache en wachtrij voor vooruitladen. Actieve sprites behouden hun
  frames. Schijfbestanden blijven staan. De waarschuwing is in een test
  gesimuleerd. Vaker opnieuw decoderen kan haperingen veroorzaken.

## Meting herhalen

Gebruik een toegewezen slot met de lokale geanimeerde sprites, Godot-exporttemplates
en Android SDK. Onderstaande opdrachten gaan uit van slot-b, een nieuwe uitvoermap
en een eigen, draaiende emulator op poort 5592. Controleer de apparaatnaam vóór
installatie. Gebruik per meting een verse appstart en wacht tot de testrunner
`BATTLE_ENTRY_WEB_QA_COMPLETE` meldt voor je de JSON-bestanden uitleest.

De gebruikte emulator draaide Android 13 x86_64 met twee virtuele CPU-kernen,
2 GiB RAM, 1280 × 720 en de GPU van de host (RTX 3070 Laptop). De debug-APK
gebruikt de Mobile-renderer, een eigen pakketnaam en geen internetpermissie.
Frame pacing stond voor deze emulator uit. De eerste run had ook een
systeemoverlay en er was wisselgeheugengebruik. Vergelijk hier alleen de
geheugentellers en de inhoud van de caches.

```sh
base=.worktrees/slot-b/frontend
out="$base/.tmp/android-budget/repeat"
ops/worktrees/slot-env slot-b -- python3 "$base/tools/export_battle_entry_web_qa.py" \
  --suite android-memory --platform android --android-renderer mobile \
  --architecture x86_64 --emulator-frame-pacing-off --java /usr/lib/jvm/default \
  --sdk "$HOME/Android/Sdk" --output "$out"
serial=emulator-5592
package=com.pokeaether.memory.slot_b
adb -s "$serial" emu avd name
adb -s "$serial" install -r "$out/android-memory.apk"
adb -s "$serial" shell am force-stop "$package"
adb -s "$serial" shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$package"
adb -s "$serial" logcat --pid="$(adb -s "$serial" shell pidof "$package" | tr -d '\r')" -s godot
# Stop logcat na de voltooiingsmelding.
adb -s "$serial" exec-out run-as "$package" cat files/android-memory-results.json
adb -s "$serial" exec-out run-as "$package" cat files/android-memory-details.json > "$out/result.json"
```

Controleer resultaatcode 0, `sheet_build.count` 96 en dezelfde `cohort` van
gesorteerde sprite-ID's. De SHA-256 was
`f807f2d4c87d40f76570e9e19b8e46720aa34b20b00c2f0bc62919782854d9e4`.
De test gebruikt lokale PNG's en animatiegegevens en roept direct de functies
voor decoderen en cachen aan. Voor 10, 25, 50 en 100 avatars simuleert hij
per groep 30 updates met gelijke posities. Dit is een synthetische belasting
zonder server, actieve map of volledige gevechtsbeurten.

Voor een snelle lokale herhaling simuleert de desktopsuite hetzelfde cachebudget.
De tweede opdracht controleert het vrijgeven van scènes buiten de actieve
scèneboom. Cerulean, Pewter, Route 3, Route 25 en de hoofdinterface lieten
in drie rondes geen vastgehouden PackedScene of verweesde nodes achter.

```sh
ops/worktrees/slot-env slot-b -- godot --rendering-method mobile --rendering-driver vulkan \
  --resolution 1280x720 --minimized --path "$base" --script res://tests/android_memory_benchmark_check.gd
ops/worktrees/slot-env slot-b -- godot --rendering-method mobile --rendering-driver vulkan \
  --resolution 1280x720 --minimized --path "$base" --script res://tools/performance/game_audit.gd -- --scene-memory
ops/worktrees/slot-env slot-b -- godot --headless --path "$base" --script res://tests/android_memory_policy_check.gd
```

## Vervolg

1. Meet de langzaamste frames bij herhaald wisselen van teams, drukke maps
   met bewegende spelers, openen van menu's en de eerste overgang naar 3D.
   Vergelijk een koude en warme cache. Houd bij hoe vaak sprites opnieuw
   gedecodeerd worden.
2. Valideer een speelsessie van minstens 30 minuten op een fysiek instaptoestel,
   eventueel via een tester. Registreer frametijden, pauzes, procesgeheugen,
   temperatuur en hervatten na achtergrondgebruik. Gebruik 33,3 ms per frame
   als voorlopig richtpunt voor 30 fps.
