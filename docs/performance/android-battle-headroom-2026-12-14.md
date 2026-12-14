# Fase 13 — Minder werk bij het openen van 2D-gevechten en de Pokédex

Basis is frontend `478ae8add`. De [proef van fase 12](android-field-validation-2026-12-14.md)
is herhaald met de [offline APK en dezelfde emulator](android-validation.md).
De emulator draait op Android 13 met twee virtuele kernen, 2 GiB RAM,
Vulkan Mobile op een RTX 3070 Laptop en 1280 × 720. De metingen zijn van
een debugversie zonder internet, met 2D, Performance en 30 FPS.

## Wijzigingen

- Gevechten laden de iconen voor Spikes, de speciale aanvalscategorie,
  de Z-Move-terugval en de verborgen Tera-knop pas wanneer ze nodig zijn.
  Grassy Terrain gebruikt op Android dezelfde achtergrondlader als de
  drie andere terreinen. De arena kiest de platformafbeelding. Co-op
  krijgt bij de opbouw zijn vertrouwde standaardplatform.
- Android maakt de drie informatiekaarten in een gevecht bij het eerste
  gebruik. Co-op krijgt zijn twee eigen kaarten bij het koppelen van de
  interface. De schaderekenmachine bewaart haar toestand en bouwt de
  verborgen inhoud pas op wanneer het paneel in beeld komt.
- Android Performance gebruikt de bij de arena geleverde afbeelding met
  dezelfde dag- en nachtbelichting. Het afspelen van de achtergrondvideo
  stopt ook bij overschakelen naar dit profiel. Bij terugkeer naar
  Balanced, Quality of Ultra kan de video weer afspelen. De aanvallen,
  de gevechtsregels en de beelden van de Pokémon blijven gelijk.
- De lege Pokédex stelt op Android de voorbeeldweergave uit tot de eerste
  selectie. De 3D-camera en de bijbehorende renderbuffers wachten op de
  eerste 3D-selectie. De samenvattingskaart heeft een eigen camera nodig
  bij het openen. Die wordt daar direct aangemaakt.
- Na een taalwissel laat Android oude vertalingen los. De actieve taal
  en Engels blijven geladen. De test wisselt door alle vier talen en
  opent het Nederlandse overzicht opnieuw. Spelers die hun taal nooit
  wijzigen besparen met deze laatste maatregel geen geheugen.

## Wat de tests meten

Het scenario `field` meet de eerste zichtbare frame-intervallen bij het
openen van het gevecht, inclusief ander werk in dat frame. Het schrijft
ook `FIELD_ENTRY_US` in het lokale testlog. Die regel splitst het aanmaken
van de scène, het koppelen aan de boom, de tijd tot het volgende frame
en het vervolgens instellen van de herhaling uit in microseconden.
De gevechtsscène is vooraf geladen. Een voorbereid wild gevecht kan de
interface al klaar hebben voordat de speler de arena ziet.

De losse `interface`-test meet de eerste opening van een lege Pokédex in
een nieuw proces. Het laden van de eerste geselecteerde Pokémon en
serververkeer vallen erbuiten. De tijdwinst bij het openen omvat dus
ook werk dat naar de eerste selectie verschuift. De proef `memory` meet
Godot-texturen en controleert na de metingen de uitgestelde onderdelen.
Proces-PSS en textuurgeheugen kunnen overlappen. Tel ze niet op.

## Drie afgeronde sessies

Eén extra poging brak af. Bij de overgang naar Home meldde Godot
`VK_ERROR_SURFACE_LOST_KHR` bij het aanbieden van een frame. Android
hervatte hetzelfde proces. De runner keurde de poging af wegens de
enginefout. Een herhaling met dezelfde APK slaagde. De oorzaak en het
gedrag op fysieke toestellen zijn nog onbekend.

Elke afgeronde sessie duurde circa elf actieve seconden, met één hervatting
en twee PSS-monsters. De gevechtscijfers omvatten ruim negen seconden
per sessie. De twee Pokédex-kolommen meten respectievelijk in de sessie
en in het losse proces.

| Proef | Eerste frame 2D (ms) | FPS 2D | p95 (ms) | >50 ms | >100 ms | Hoogste PSS (MiB) | Pokédex (ms) | Los (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 144,50 | 29,50 | 43,2 | 8 | 2 | 490,53 | 60,49 | 39,92 |
| 2 | 138,57 | 29,55 | 43,8 | 9 | 2 | 504,95 | 59,51 | 42,09 |
| 3 | 137,16 | 29,60 | 43,4 | 5 | 2 | 504,49 | 59,40 | 42,58 |
| Mediaan fase 13 | 138,57 | 29,55 | 43,4 | 8 | 2 | 504,49 | 59,51 | 42,09 |
| Mediaan fase 12 | 170,42 | 29,31 | 44,0 | 6 | 2 | 515,47 | 83,27 | 92,24 |

De mediane duur van het eerste gevechtsframe daalde met 19% en die van
de losse Pokédex-opening met 54%. Het aantal frames boven 50 ms nam in
de mediaan toe van zes naar acht. Het aantal boven 100 ms bleef twee.
De strenge rapportcontrole gaf driemaal code 2 wegens de beperkte
testdekking en de lange gevechtsframes. Ook de 500 MiB-grens bleef bij
twee sessies overschreden. De extra marge tot 450 MiB ontbreekt.

| Proef | Scène maken (ms) | Koppelen (ms) | Tot volgend frame (ms) | Herhaling instellen (ms) |
| --- | ---: | ---: | ---: | ---: |
| 1 | 24,70 | 48,35 | 53,43 | 109,66 |
| 2 | 23,77 | 47,39 | 43,91 | 98,80 |
| 3 | 25,25 | 46,02 | 42,10 | 88,75 |

Deze tijdvakken lopen over meerdere frames. De laatste kolom bevat ook
het maken van de testgegevens. Volgende stap is dit deel verder op te
splitsen en de voorbereiding van een echt gevecht apart te meten.

## Geheugen

In de afzonderlijke textuurmeting daalde het gebruik ten opzichte van
[fase 11](android-headroom-2026-12-14.md) bij het laden van het wereldscript
van 55,66 naar 21,23 MiB en in de eerste gevechtsscène van 73,41 naar
38,92 MiB. Alle drie scènes lieten dezelfde waarde zien. Na opruimen
bleef 24,86 MiB over. Deze proef opent de uitgestelde onderdelen pas
na het meten.

De drie sessies met de tussenversie vóór het vrijgeven van vertalingen
hadden PSS-maxima van 475,13, 516,42 en 516,82 MiB. Door de spreiding en
het lage aantal monsters is de precieze bijdrage van de taalwissel
onzeker. Tijdens het laden van de interface van die tussenversie, vóór
de sessie, liet één losse ADB-meting 613,9 MiB zien. De sessiemetingen
missen zulke laadpieken. Meet daarom ook de opstartfase afzonderlijk.

## Korte stadsproef

De twee rondes van `soak --soak-probe` bevatten elk 18 seconden met 25
bewegende spelers en zes seconden 2D-herhaling. De proef meet de opbouw
inclusief het instellen van de herhaling apart, vóór de FPS-telling.
Dit verklaart waarom deze cijfers afwijken van de sessies hierboven.

| Onderdeel | Fase 12 | Fase 13 |
| --- | ---: | ---: |
| Gevecht gereed in ronde 1 (ms) | 301,54 | 229,93 |
| Gevecht gereed in ronde 2 (ms) | 151,79 | 110,34 |
| Stad, FPS / p95 (ms) | 30,00 / 33,47 | 30,00 / 33,47 |
| Gevecht, FPS / p95 (ms) | 30,01 / 37,42 | 30,12 / 36,47 |
| Gevechtsframes >50 / >100 ms | 2 / 0 | 1 / 0 |
| Texturen na opruimen (MiB) | 72,14 | 37,66 |
| Mediane PSS (MiB) | 472,48 | 469,11 |
| Hoogste PSS (MiB) | 483,13 | 515,15 |

In beide rondes bleven na het opruimen nul losse nodes achter. Het eerste
ADB-monster na 11,23 seconden was het hoogste. De negen volgende metingen
bleven op of onder 472,03 MiB. Met de wisselende timing van het laden en
de steekproeven blijft de piek onzeker. De duurtest van 30 minuten en
de praktijkproef op een toestel met 3–4 GB RAM staan voor deze versie open.

## Gerichte regressiecontroles

De 56 Python-controles voor de Android-runner, benchmarks en veldrapporten
slaagden. De Godot-controles omvatten onder meer co-op, dubbels, terrein,
infokaarten, de schaderekenmachine, lokalisatie en de Pokédex in 2D en 3D.
De 3D-stadionproef met Android-kenmerken op de desktop meldt de overstap
naar 3D nu via hetzelfde signaal als de instellingen. Daarmee slaagt ook
het hergebruik van beide modellen in de tweede ontmoeting. Alleen de
testopstelling voor 3D is hiervoor aangepast.

De gewone desktopproef `battle_screen_host_check` bleef steken op de
[bekende Team Preview-controle](startup-latency-2026-10-07.md) op regel 71.
De offline variant met een lege `POKEAETHER_3D_STAGE_REPORT` slaagde.
Enkele Godot-processen meldden bij afsluiten ObjectDB-waarschuwingen,
onder meer bij de herhaling en 3D-voorbeelden. De proef van de webroutes
slaagde. Een volledige browsersessie en een geïnstalleerde 3D-catalogus
zijn hier niet getest.
