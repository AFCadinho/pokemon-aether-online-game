# Android, fase 5C — 3D-aanvallen

## Aanpassingen

- In een gewoon experimenteel Android-gevecht met de Mobile-renderer gebruikt
  de game één bestaand laadframe om maximaal één effect onzichtbaar voor te
  bereiden. De eerste bruikbare aanval uit de ontvangen lijst van de speler
  krijgt voorrang. Alleen Flamethrower, Thunderbolt, Rock Slide, Draco Meteor
  en Tackle hebben een geteste reset. Zonder tijdige aanvraag, bij teamkeuze,
  uitgeschakelde animaties of in 2D slaat de game dit over. Het bestaande
  uitgebreidere experiment met meerdere samples blijft apart inschakelbaar.
- De steekproef gebruikt vaste ankerpunten en een eigen tijdstip. Bij het
  eerste gebruik krijgt het effect de actuele klok, coördinaten en uitkomst.
  Het wordt eenmalig overgedragen. Annuleren en terugvallen naar 2D ruimen
  ongebruikte effecten op. Er is geen extra wachtlus of invoerblokkade. Het
  aanmaken van het effect kan het bestaande laadframe wel langer maken.
- De nieuwe gedeelde cache bevat alleen vaste shaderprogramma’s en maximaal
  negen onveranderlijke geometrieën. De shaderbron bepaalt de identiteit,
  inclusief varianten voor bijvoorbeeld sneeuw en tweezijdige oppervlakken.
  Kleuren, tijd, zichtbaarheid, materialen en knooppunten blijven per aanval
  gescheiden. Ook desktop gebruikt deze optimalisatie. Overstappen naar 2D
  wist de cache. De bestaande bibliotheek met 3D-afbeeldingen blijft uitgesteld.
- Low gebruikt circa de helft en Medium circa driekwart van de decoratieve
  deeltjes in geselecteerde effecten. High en Ultra houden de oorspronkelijke
  aantallen. De hoofdstraal, alle vijf vallende rotsen en de vijf meteoren
  blijven intact. Er verandert niets aan de spelregels of het raakmoment.

## Meetmethode

De offline debug-APK gebruikt Godot 4.6.2 Mobile op dezelfde Android 13-
emulator met 2 GiB RAM, twee x86_64-kernen, SwiftShader en uitgeschakelde
emulator-framepacing. De test rendert alleen de effecten in een 320 × 180-
viewport zonder modellen, geluid of arena. De 3D-bibliotheek wordt vóór
de eerste tijdmeting geladen. De benchmark roept de echte effectfabriek aan
en test de onvoorbereide route. De aparte instaptest controleert het
voorbereiden en overdragen van een effect.

Per aanval worden acht identieke tijdstippen bemonsterd bij een duur van twee
seconden, eerst op Low en vervolgens op Ultra. Binnen ieder profiel wordt de
aanval direct herhaald. De piek is het hoogste aantal gebruikte meshinstanties
op die acht tijdstippen. De opbouwtijd omvat de creatie en start van het
effect. De latere animatiestappen en het wachten op de GPU vallen erbuiten.

## Resultaten op Low

Drie nieuwe app-processen per build, in volgorde oud, nieuw, nieuw, oud,
oud, nieuw. De drivercache is niet handmatig gewist. Andere gerichte tests draaiden
deels op dezelfde host. De tabel geeft de medianen in milliseconden, oud → nieuw.
De laatste kolom telt de acht handmatig aangeroepen animatiestappen bij
herhaling bij elkaar op. Die som is geen afzonderlijke frametijd.

| Aanval | Piek onderdelen | Eerste opbouw | Herhaalde opbouw | Acht stappen bij herhaling |
|---|---:|---:|---:|---:|
| Blizzard | 12 → 8 | 42,33 → 15,92 | 47,30 → 1,66 | 2,01 → 1,96 |
| Bubble Beam | 31 → 16 | 0,30 → 0,34 | 0,27 → 0,26 | 15,06 → 3,95 |
| Draco Meteor | 30 → 20 | 39,69 → 42,71 | 0,35 → 0,33 | 17,90 → 18,63 |
| Flamethrower | 26 → 15 | 0,27 → 0,31 | 0,23 → 0,32 | 4,57 → 4,46 |
| Hyper Beam | 6 → 6 | 24,09 → 26,18 | 23,31 → 1,50 | 17,11 → 16,38 |
| Ice Beam | 19 → 12 | 11,95 → 12,66 | 11,31 → 0,71 | 33,95 → 35,45 |
| Leaf Storm | 13 → 9 | 100,02 → 53,31 | 93,10 → 0,93 | 14,76 → 14,31 |
| Rock Slide | 27 → 18 | 43,45 → 44,89 | 0,41 → 0,60 | 14,10 → 16,65 |
| Surf | 8 → 8 | 36,18 → 38,43 | 35,13 → 1,14 | 1,52 → 1,46 |
| Thunderbolt | 11 → 9 | 0,33 → 0,30 | 0,25 → 0,25 | 2,85 → 2,94 |

Bij de tweede opbouw zijn de verschillen het grootst voor Leaf Storm,
Blizzard, Surf, Hyper Beam en Ice Beam. De eerste opbouw blijft soms duur.
Draco Meteor, Hyper Beam, Ice Beam, Rock Slide en Surf hadden bij die eerste
opbouw een iets hogere mediaan. Ook de latere stappen van Rock Slide duurden
langer. De oorzaak daarvan kan uit drie runs op software-rendering niet
worden vastgesteld. Voor alle twintig uitvoeringen samen op Low daalde de
mediane som van opbouw en animatiestappen van 933,25 naar 571,55 ms
(ongeveer 39%). Dit telt uitsluitend de gemeten aanroepen op.

In elk van de drie vergelijkingen daalde de Godot-teller voor compilaties
van Surface-pipelines over de Low-reeks van 48 naar 32. In de daaropvolgende
Ultra-reeks ging de teller van 38 naar 14. Tellers kunnen vertraagd oplopen
en geven geen directe maat voor de tijd van de GPU. De aantallen onderdelen
op Ultra kwamen op alle 80 meetpunten overeen. Er is geen pixelvergelijking
gedaan. De nieuwe APK controleert ook de tussenliggende detailniveaus met
Flamethrower, na de twee vergelijkbare reeksen.

De tien aanvallen in de APK bevatten geen Bleakwind Storm. Na het bouwen
wees een afzonderlijke veldtest uit dat die aanval bij een lege cache zijn
spiraal kon missen. De selectielijst is gecorrigeerd en de elementaire
tests wissen nu de cache voor elke nieuwe aanval.

## Controle en herhaling

Gebruik `ops/worktrees/slot-env SLOT --` met de toegewezen frontend als
Godot-project.

- Exporteer met `tools/export_battle_entry_web_qa.py --suite android-move-budget --platform android --android-renderer mobile --architecture x86_64 --emulator-frame-pacing-off`
  en de lokale opties voor SDK, Java en uitvoermap. Het resultaat staat in
  `user://android-move-budget-details.json`. Vergelijk per aanval
  `samples`, `setup_us`, `cpu_us` en `pipelines`. De vier tellers zijn
  respectievelijk Canvas, Mesh, Surface en Draw.
- Draai `tests/android_battle_entry_preparation_check.gd` met
  `CHECK_SINGLE_MOVE=1` en Vulkan Mobile voor de gewone route. De test
  doorloopt de normale start, een vooraf zichtbare arena, teamkeuze en
  een late aanvraag. Alleen de eerste twee hadden in deze test al een
  beschikbare aanval tijdens het laden.
- Draai `tests/android_prepared_cast_check.tscn` met en zonder
  `CHECK_SINGLE_MOVE=1`. Beide routes vergelijken vijf effecten met een
  nieuwe instantie na wijziging van de klok, de kant en de coördinaten.
  Elke route controleert 120 momenten voor raken, missen en blokkeren.
- `tests/move_resource_isolation_3d_check.tscn` controleert onder meer
  gedeelde geometrie, onafhankelijke materialen en vrijgave na annuleren.
  `tests/android_memory_policy_check.gd` controleert uitgesteld laden en
  de terugkeer naar 2D. Bij de eerste implementatie hielden statische
  velden op de effectklassen resources vast bij het afsluiten. De aparte
  cache haalde deze afhankelijkheid weg. De herhaalde test sluit schoon af.

De test voor 24 aanvallen in vier posities vereist de Android-vlaggen al
bij het starten van de procesboom. Rechtstreeks starten van de testscène
op Linux leidde tot een fout in de desktopcode voor skeletgeometrie. Met
`android,android_3d_experimental` ingesteld in `SceneTree._init()` vóór het
laden van `tests/android_3d_move_execution_check.tscn` slaagde de test zonder
die fout. De afzonderlijke Vulkan-test `tests/android_move_shader_check.gd`
stelt deze vlaggen zelf in en slaagde eveneens voor 24 aanvallen.

De metingen bewijzen geen FPS-winst op een fysieke telefoon. Voor de volgende
praktijktest zijn de duur van het eerste laadframe, het eerste zichtbare
gebruik van een aanval en de 95e en 99e percentielen van de frametijd in
een volledig gevecht het belangrijkst. Controleer ook het uiterlijk van Low
en Medium op een klein scherm.
