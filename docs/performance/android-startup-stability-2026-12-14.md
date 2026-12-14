# Fase 14 — Opstartgeheugen, 2D-gevechten en hervatten

De basis is frontend `1a6f3dba4` uit [fase 13](android-battle-headroom-2026-12-14.md).
De [offline validatie](android-validation.md) gebruikt de geïsoleerde Android
13-emulator met 2 GiB RAM, twee virtuele kernen, 1280 × 720, Vulkan Mobile
en een RTX 3070 Laptop als host-GPU. De debug-APK gebruikt 2D, Performance
en 30 FPS. De GPU, temperatuur en het energieverbruik zijn niet representatief
voor een goedkope telefoon. De proef gaat zonder account of netwerk.

## Wat er is veranderd

- Android laadt de interface voor de wereld eerst op de achtergrond. De
  laadpagina houdt de scène vast tot de wereld is geladen. Godot kan
  dezelfde scène dan hergebruiken. Dertien optionele panelen worden op
  Android pas opgevraagd als het bijbehorende venster wordt gemaakt.
- Zodra de arena bekend is, begint Android het omgevingsprofiel te laden
  terwijl de gevechtsinterface wordt opgebouwd. De aanroep wacht bij het
  ophalen als de achtergrondtaak nog bezig is. Ook bij mislukte opbouw
  wordt de aanvraag afgehandeld. Alleen het laatste profiel blijft bewaard.
- De twaalf kleine teamiconen op het gevechtsveld slaan op Android de
  verborgen naam- en HP-kolom over. Statusbadges blijven zichtbaar. De
  volledige teamknoppen behouden hun HP-balk. Deeltjes starten pas bij het
  juiste weer. De platformen laden de beelden voor vier gevaren bij gebruik.
- Bij pauzeren onderbreekt de app het tekenen van nieuwe frames. De app
  herstelt alleen een onderbreking die ze zelf heeft ingesteld. Een
  systeemdialoog die alleen de focus overneemt laat het beeld actief.
  De prestatiemeting wacht op zowel hervatting als focus.

## Opstartproef

De optionele ADB-meting loopt vanaf het starten van het proces tot de
eerste waarneming van de actieve herhaling. De proef bevat de echte HUD
en gevechtsscène, lokale sprites en het wisselen van taal. De wereld
en de kaartwissel zijn hier gesimuleerd. Dit meet de laadvolgorde zonder
inloggen en zonder de volledige online wereld. De meetpunten vallen
ongeveer 0,3 seconden uit elkaar en kunnen korte pieken missen.
Voor de metingen hieronder is per poging een nieuw proces gestart.

| Hoogste PSS (MiB) | 1 | 2 | 3 | Mediaan |
| --- | ---: | ---: | ---: | ---: |
| Fase 13 | 690,44 | 692,73 | 711,90 | 692,73 |
| Fase 14 | 623,75 | 668,43 | 667,29 | 667,29 |

De mediaan daalde met 25,44 MiB (3,7%). Dit is een kleine reeks.
Een eerdere tussenversie met de nieuwe laadvolgorde maar met verwijzingen
naar de specifieke scripts van menu's kwam op 631,40, 685,16 en 798,97 MiB.
De uiteindelijke versie gebruikt voor deze verwijzingen het basistype
`Control`. De losse interfaceproef controleerde dat vier menu's na het
laden van de HUD nog niet als scène in de cache stonden en daarna konden
worden aangemaakt. Het opbouwen van de HUD kostte één keer 2,65 s,
tegen 3,14 tot 3,23 s in fase 13. De eerste opening van een uitgesteld
menu kan nu extra werk vragen.

De drie opstartproeven, de drie gewone sessies hieronder en de afzonderlijke
sessietest hervatten na Home in hetzelfde proces. Het Nederlandse rapport
was na terugkeer zichtbaar. De sessietest bevestigde ook dat de limiet bij
inactiviteit naar 15 FPS ging. De Vulkan-fout bij Home uit fase 13 trad in
deze zeven pogingen niet op. Een frame dat al is ingediend kan nog met
het verdwijnen van het oppervlak samenvallen.

## Drie sessies zonder opstartmetingen

De lokale prestatietest meet per sessie ongeveer elf actieve seconden.
Ruim negen seconden daarvan zijn gevecht. Er zijn twee PSS-monsters per
sessie. Drie seconden op het startscherm van Android vallen buiten de FPS.
De tijd voor het instellen van de herhaling is opgenomen in de totale
opbouwtijd. Die omvat ook het aanmaken van de testgegevens, de aanvraag
voor de arena, het opbouwen en koppelen van de scène, het wachten tot het
volgende frame en het ophalen van de arena. Deze proef meet één offline
route. In de game kan de interface al voorbereid zijn of kan de arena
direct na het koppelen nodig zijn.

| Proef | Opbouw (ms) | Eerste frame 2D (ms) | FPS | p95 (ms) | >50 ms | >100 ms | Hoogste PSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 164,63 | 130,92 | 29,73 | 42,7 | 3 | 1 | 477,39 |
| 2 | 204,49 | 149,22 | 29,56 | 43,8 | 5 | 2 | 486,56 |
| 3 | 172,21 | 125,58 | 29,74 | 43,0 | 9 | 2 | 485,52 |
| Mediaan fase 14 | 172,21 | 130,92 | 29,73 | 43,0 | 5 | 2 | 485,52 |
| Mediaan fase 13 | 213,88 | 138,57 | 29,55 | 43,4 | 8 | 2 | 504,49 |

Voor fase 13 is de opbouwtijd per proef gereconstrueerd uit de vier
aaneensluitende tijdvakken in `FIELD_ENTRY_US`. De mediane opbouw duurde
19% korter. Het ophalen van de arena kostte 15 tot 22 microseconden nadat
de achtergrondtaak de rest van de opbouw had kunnen benutten. Het eerste
frame werd 6% korter. Haperingen bleven bestaan. De strenge controle
gaf drie keer code 2 door onvolledige dekking en frames boven 100 ms.
In alle drie gevallen bleef de gemeten sessie-PSS onder 500 MiB.

## Afzonderlijke geheugentest

De losse geheugentest mat 16,23 MiB aan texturen bij het wereldscript,
33,92 MiB bij de eerste gevechtsscène en 19,86 MiB na opruimen. Bij
alle drie meetpunten is dat 5 MiB minder dan in fase 13. Tel deze
cijfers niet op bij proces-PSS. De proef controleerde ook het opvragen
van de vier platformeffecten, de compacte statusbadge en de volledige
HP-balk met vergiftigingsicoon.

Bij eerdere pogingen stopte de emulator op de host-GPU meerdere keren
met `Encountered device lost`. De APK van fase 13 slaagde in de
controleproef en dezelfde fase 14-proef slaagde met SwiftShader. Bij een
uitval met doorlopend loggen waren alle 96 spritebladen al verwerkt.
De aanvullende controles na de metingen loggen nu de stappen afzonderlijk
en wachten op `frame_post_draw` voordat de test het geladen terrein, de
status of het platformeffect wist. De snelle zichtbaarheidsschakelingen
tijdens het laden en alle controles zijn behouden. Alleen de test is
hiervoor aangepast. Daarna slaagde de proef drie keer achter elkaar op de
host-GPU met dezelfde textuurmetingen. Het emulatorlog meldde nog wel
ongeldige kleurbuffers bij afsluiten. De precieze oorzaak van de GPU-fout
is nog onbekend. Eén andere poging kort na het starten van Android eindigde
al bij een configuratiewijziging, vóór de eerste geheugenmeting.

## Duurtest met 25 bewegende spelers

De definitieve APK draaide 30 rondes van 45 seconden stad en 15 seconden
2D-herhaling. Cerulean en Pewter wisselden af. Met het laden en opruimen
duurde de proef 1.840,78 seconden. De controle in `android_validation.soak`
accepteerde de duur, alle rondes en de dekking van de geheugenmetingen.

| Meetpunt | Stad | Gevecht |
| --- | ---: | ---: |
| Gemiddelde FPS | 30,00 | 30,07 |
| p95 (ms) | 33,43 | 36,80 |
| Langste frame (ms) | 55,22 | 85,35 |
| Frames >50 ms | 1 van 40.530 | 2 van 13.554 |
| Frames >100 ms | 0 | 0 |

De duurtest meet de opbouw **apart** van de speelvensters. Het eerste
gevecht was na 182,08 ms gereed, de mediaan over 30 rondes was 109,6 ms.
De p95 in gevechten bleef boven het extra doel van 34 ms. De proef
bevat geen live server, NPC's of volledig ingelogde HUD.

| Procesgeheugen | MiB |
| --- | ---: |
| Hoogste van 62 ADB-metingen | 472,06 |
| Mediaan | 457,54 |
| Mediaan eerste tien | 459,13 |
| Mediaan laatste tien | 452,32 |
| Hoogste swap-PSS | 0,30 |

De hoogste steekproef bleef onder 500 MiB. Het ruimere doel van 450 MiB
blijft open. Er was geen aanhoudende stijging in deze reeks. Na elke
ronde telde de test 421 nodes en geen achtergebleven losse nodes.
Van ronde 2 tot en met 30 steeg het statische geheugen na opruimen met
1,36 MiB. Het textuurgeheugen bleef 32,66 MiB.

De [vorige volledige duurtest](android-headroom-2026-12-14.md) in fase 11
had een lagere mediane PSS van 418,13 MiB en een vergelijkbare hoogste
steekproef van 469,91 MiB. De mediane opening van een herhaling duurde
toen 165,8 ms. De korte proef van fase 13 duurde twee rondes en dient
daarom niet als referentie voor lang spelen.

## Gerichte regressiecontroles

Alle 58 Python-tests en 20 gerichte Godot-controles op de computer slaagden.
Daarbij zaten de afzonderlijke pauze- en focusmeldingen, het opvragen van
menu's, vertalingen, partijstatus, gevechtsovergangen, herhalingen, co-op,
dubbels, 3D-stadion en de webroutes.
Bij het afsluiten van de Godot-proeven voor herhalingen, dubbele
gevechten en het 3D-stadion waren er ObjectDB-waarschuwingen. Deze
waarschuwingen zijn niet meegerekend in de nodecontrole op Android.
De volledige browser, een fysiek toestel en een online sessie zijn in deze
fase niet getest.
