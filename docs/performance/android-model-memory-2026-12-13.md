# Android, fase 5B — geheugen voor 3D-modellen

## Wat de limiet doet

Naast de bestaande grens van twee scènes en 64 MiB aan brondata geldt op
Android een limiet voor de geschatte omvang van unieke texturen. De eerste
grens die wordt bereikt, bepaalt welke scène uit de cache verdwijnt.
De limieten volgen de effectieve 3D-kwaliteit, inclusief handmatige voorkeuren.

| 3D-kwaliteit | Texturen in de cache | Verloopt na laatste cachegebruik |
|---|---:|---:|
| Low | 32 MiB | 20 s |
| Medium | 64 MiB | 45 s |
| High | 96 MiB | 90 s |
| Ultra | 160 MiB | 120 s |

Dit zijn startwaarden. Low biedt ruimte voor meerdere kleine modellen of
bijvoorbeeld één Gliscor. Ultra kan de combinatie Dragonite en Roaring Moon
bewaren. Het spel controleert elke vijf seconden en bij cachetoegang of de
termijn verstreken is. Bij omschakelen naar 2D leegt het de cache meteen.
Bij een Android-geheugenwaarschuwing stopt ook het vullen gedurende 30 seconden.
Bij lange gevechten kunnen eerder geladen modellen daarna opnieuw laadtijd kosten.

Een actieve weergave houdt zelf vast wat zij nodig heeft. Een tweede weergave
kan na verificatie via maximaal vier zwakke verwijzingen nog levende scènes
delen, ook als die te groot zijn om te bewaren. Alleen identieke sleutels met
hetzelfde pad, dezelfde hash, actietiming en eventuele pack-identiteit tellen.
Deze verwijzingen houden geen modellen in leven en geven geen recht om
controles op bestanden of de eerste render over te slaan. De bestaande
gedeelde texturen in modelpacks blijven gedeeld.

## Lokale steekproef

De snelle controle leest scène- en materiaalgegevens, inclusief de twee
lichtvarianten en shadertexturen. Iedere unieke textuurinstantie telt één keer
voor de hele cache. De schatting rekent met vier bytes per pixel en een
volledige mipmapketen. Er is geen GPU-uitlezing of extra modelinstantie
nodig. De offline controle leest wél de afbeeldingsdata voor vergelijking.
De cijfers omvatten geen geometrie, animaties, actieve acteurs, driverbuffers
of andere spelonderdelen. Ze voorspellen dus geen totaal RAM- of VRAM-gebruik.

Godot 4.6.2 op desktop zonder grafische uitvoer vond in 34 lokale bestanden
(18 gewone modellen en 16 shiny-varianten) samen 515 textuurinstanties,
geteld per bestand. De snelle en de volledige controle vonden per bestand
hetzelfde aantal. De mediaan van de snelle controle was 276 µs, de hoogste
waarde 579 µs. Dit is één lokale run, zonder inladen of GPU-werk.

| Gewone variant | Bestand MiB | Afbeeldingsdata MiB | Schatting MiB | Texturen | Driehoeken |
|---|---:|---:|---:|---:|---:|
| Accelgor | 0,57 | 4,00 | 5,33 | 4 | 5.104 |
| Mega Garchomp | 3,29 | 7,19 | 9,58 | 7 | 5.990 |
| Gliscor | 2,75 | 16,75 | 25,00 | 9 | 5.998 |
| Charmander | 4,07 | 20,61 | 32,001 | 22 | 3.706 |
| Hydrapple | 6,29 | 21,94 | 33,00 | 19 | 15.708 |
| Dragonite | 11,75 | 36,13 | 56,67 | 20 | 5.890 |
| Roaring Moon | 17,07 | 53,13 | 83,33 | 25 | 11.722 |
| Spiritomb | 32,33 | 119,00 | 186,67 | 35 | 3.806 |

Spiritomb bevat binnen dit losse bestand 24 MiB aan strikt identieke
afbeeldingsdata die de offline analyse als deelbaar herkent. Voor Roaring
Moon is dat 8,5 MiB. Dit zijn kansen voor de offline export van modellen.
De geverifieerde packs kunnen deze gegevens al delen. De game vergelijkt
geen pixels tijdens het laden en herschrijft geen bestaande bestanden.

Hydrapple heeft in deze steekproef de meeste driehoeken. Spiritomb heeft
er veel minder en de grootste texturen. Geometrie vereenvoudigen zou die
texturen ongemoeid laten. Daarom blijven alle bestaande modellen en
animaties behouden. Meet eerst de GPU-frametijd met vier zware modellen op
een fysieke telefoon voordat er een extra geometrievariant komt.

## Controles

- Dubbelgevecht met vier verschillende modellen, in volgorde Dragonite,
  Roaring Moon, Charmander en Gliscor. Met alleen de oorspronkelijke limieten
  bleven de laatste twee in de cache, samen 59.770.224 geschatte textuurbytes.
  Low hield alleen Gliscor vast, 26.214.388 bytes. Dat is 56% minder in de
  cache voor deze volgorde. Alle vier waren tegelijk bruikbaar en een tweede
  weergave hergebruikte dezelfde vier scènes. Na een waarschuwing bleven
  de actieve scènes bruikbaar. De test controleert ook opruimen bij wisselen.
- Coöp met vier posities en twee verschillende modellen op desktop met Vulkan
  Mobile. Medium hield voor de gesimuleerde waarschuwing 56,67 MiB vast en
  daarna nul. De camera, lichtlaag, aanvallen, partnerwissel, fallback en
  herstel bleven werken. Zonder grafische uitvoer mislukte de cameracontrole
  al vóór de wijziging door ontbrekende skeletinformatie. Gebruik voor deze
  test de grafische renderer.
- Offline Android 13-debug-APK op de emulator met 2 GiB, twee x86_64-kernen,
  1280 × 720 en Vulkan via SwiftShader. De test gebruikt gesimuleerde
  textuurafmetingen en een expliciet verstuurde geheugenwaarschuwing.
  Alle controles slaagden, inclusief vier kwaliteitsniveaus, gedeelde en
  afzonderlijke texturen, verlopen van cache-items, 2D, vrijgave en hervatten
  na de wachttijd. Deze test meet geen FPS, fysieke geheugendruk of batterij.

## Herhalen

Gebruik de toegewezen slotomgeving via `ops/worktrees/slot-env SLOT --` met
Godot en `--path .worktrees/SLOT/frontend`. Gebruik `--script res://tests/…`.

- `model_texture_budget_audit.gd` met `--headless` en na `--` de absolute
  paden naar lokaal beoordeelde scènes.
- `model_memory_doubles_check.gd` met `--headless` en `MODEL_FOUR` als pad
  naar de lokale catalogus met de vier genoemde modellen.
- `battle_3d_doubles_check.gd` met `--rendering-method mobile --rendering-driver vulkan`,
  `CHECK_COOP_MODEL_MEMORY=1` en `SUMMARY_MODEL_CATALOG` voor de lokale
  combinatie Dragonite en Roaring Moon.
- `android_model_memory_check.gd` met `--headless` of de offline export via
  `tools/export_battle_entry_web_qa.py --suite android-model-memory --platform android --android-renderer mobile`
  met de eigen SDK-, Java- en uitvoerpaden. Het resultaat staat in
  `user://android-model-memory-details.json`.
