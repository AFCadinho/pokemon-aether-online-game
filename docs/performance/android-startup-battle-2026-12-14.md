# Fase 17 — Opstartgeheugen en het openen van 2D-gevechten

De basis is frontend `08876f0cc` uit [fase 16](android-world-memory-2026-12-14.md).
De nieuwe APK bevat de wijzigingen van `ec8a56e54`.
De [offline stadsproef](android-validation.md#stad-met-volledige-interface)
laadt de wereld, Cerulean City, de interface en 25 gesimuleerde spelers.
Elke poging begint in een nieuw proces en bevat drie korte herhalingen.
De debug-APK gebruikt Performance, 2D en 30 FPS op de Android 13-emulator
met twee virtuele x86_64-kernen, 2 GiB RAM en 1280 × 720. Vulkan Mobile
gebruikt de RTX 3070 Laptop van de host.

## Diagnose

Bij de eerste diagnose steeg de hoogste statische geheugenteller van
Godot tijdens de voorbereiding van de wereldinterface van 131 naar
363 MiB. De host stond onder zware geheugendruk en de swap-PSS van de
app kwam boven 170 MiB uit. Die poging valt buiten de vergelijking.

Een tweede diagnose met tijdelijke tijdstempels wees op de eerste
indeling van het gevechtsscherm en de koppeling met de chat. Samen
kostten die drie keer 155 tot 185 ms. Het blokkeren van de wereld met de
bijbehorende controle van de speler kostte mediaan 26 ms. De aanvraag
voor de omgeving was bij het ophalen al vrijwel klaar. De tijdstempels
zijn verwijderd. De afzonderlijke stappen blijven meetbaar in de
stadsproef via `stagesUs`.

## Wijzigingen

- Android bereidt eerst het script van de wereldinterface voor en
  daarna de scène. Het voorbeeld van de speler gebruikt de bestaande
  spelersscène op aanvraag. De verwijzing naar het ongebruikte
  avatarscript is vervallen.
- Het gevechtsmenu voor vrienden en gilden laadt het betreffende
  venster bij gebruik en controleert eerst of het al openstaat.
- De interface hergebruikt op Android één eigen lettertype met dezelfde
  tekens en hetzelfde Chinese reservelettertype. Bij een geheugenwaarschuwing laat de
  cache het lettertype los. Een actief gevecht houdt zijn eigen verwijzing.
- Lege portretslots maken geen apart tekenoppervlak aan. Bij een
  herhaling weet de interface vóór de eerste indeling al dat de
  identiteit uit de opname komt.
- De controle op water en de toestand van de volger blijven bij het
  betreden en verlaten van gevechten actief. Bij dezelfde kaart
  gebruikt de speler de bekende kaartlagen. Een andere kaart of een
  expliciete verversing haalt de lagen opnieuw op.

## Opstarten tot de stad

De extra ADB-metingen lopen tot de eerste meting van de stad met de
gesimuleerde spelers. De processen uit deze tabel zijn uitgesloten van
de reguliere metingen van frametijden en overgangen.

| APK en testmoment | Metingen | Hoogste PSS (MiB) | Tijdstip (s) | Hoogste swap-PSS (MiB) |
| --- | ---: | ---: | ---: | ---: |
| Fase 16, eerder | 37 | 616,28 | 6,50 | 0,31 |
| Fase 16, eerder | 38 | 616,83 | 7,16 | 0,32 |
| Fase 17, eerste poging | 43 | 638,72 | 7,18 | 1,21 |
| Fase 16, herhaald na herstart | 46 | 796,35 | 7,72 | 0,23 |
| Fase 17, na herstart | 64 | 608,69 | 15,79 | 0,25 |

De emulator stopte na de eerste succesvolle opstartproef, vóór de
volgende test. Het emulatorlog bevat grafische fouten en de controle
van de emulatornaam via ADB liep vast. Na de herstart volgden een
veldproef, de vorige APK en de nieuwe APK. De oorzaak van de uitval
is onbekend. Geen van de afgeronde proeven is weggelaten uit de tabel
vanwege een hoge piek.

De hoogste statische waarde bij het laden van de wereldscène daalde in
Godot van 362,63 naar 361,09 MiB. De proces-PSS wisselt veel sterker.
De wisselende belasting van de host, de tijden tussen steekproeven en
de kleine steekproef maken een betrouwbare uitspraak over de verandering
van de opstartpiek onmogelijk. Beide versies overschrijden 500 MiB.

## Drie reguliere stadsproeven

De eerste proef draaide vóór de herstart van de emulator en de andere
twee erna. De hoogste swap-PSS in zes aanvullende metingen was 189 KiB.
De Linux-geheugendruk op de host (`/proc/pressure/memory`, `full avg10`)
lag bij diezelfde controles tussen 1,64 en 4,24 procent. Bij fase 16 was
dat 0 tot 0,07 procent. De belasting kan ook de laadtijden, overgangen
en frames beïnvloeden. Uit deze reeks alleen valt geen oorzaak af te leiden.

| Proef | Stad laden (s) | PSS stad (MiB) | Hoogste 2D (MiB) | Hoogste van acht (MiB) | Overgang 1 (ms) | Overgang 2 (ms) | Overgang 3 (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 8,48 | 510,35 | 534,87 | 575,24 | 401,50 | 246,11 | 177,70 |
| 2 | 11,61 | 529,15 | 556,39 | 556,39 | 515,93 | 302,77 | 288,65 |
| 3 | 12,25 | 529,47 | 555,70 | 555,70 | 640,16 | 351,98 | 224,72 |

De eerste overgang is de eerste herhaling in een nieuw proces. Het
eindpunt is het volgende getekende frame. Dat kan nog de overgang tonen.
In onderstaande tabel staat de mediaan per groep, in milliseconden.

| Versie | Tot terugkeer startfunctie | Tot volgend frame | Eerste keer (3) | Volgende keren (6) |
| --- | ---: | ---: | ---: | ---: |
| Fase 16 | 293,79 | 352,26 | 431,14 | 346,80 |
| Fase 17 | 210,11 | 302,77 | 515,93 | 267,38 |

De eerste overgang duurde in deze reeks 84,79 ms langer. Bij herhaling
was het volgende getekende frame er 79,42 ms eerder. Vooral het koppelen
van de interface verschilt tussen de eerste en latere gevechten.

| Mediane stap (ms) | Aanmaken | Koppelen | Omgeving ophalen | Herhaling instellen | Wereld blokkeren | Volgend frame |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Eerste keer | 47,445 | 303,804 | 0,034 | 77,989 | 3,761 | 78,48 |
| Volgende keren | 16,056 | 82,629 | 0,009 | 66,796 | 6,702 | 88,83 |

| Speelvenster | FPS fase 16 | FPS fase 17 | Boven 50 ms | Boven 100 ms | Langste frame |
| --- | ---: | ---: | ---: | ---: | ---: |
| Stad | 30,14 | 29,86 | 16 van 1.347 | 1 | 223,37 ms |
| 2D-herhaling | 30,09 | 29,26 | 36 van 1.319 | 2 | 356,68 ms |

De laatste drie kolommen gaan over fase 17. Alle drie de rapporten
geven bij `--world --strict` code 2 voor geheugen en overgangstijd.
Proef 2 geeft ook signalen voor stad, gevecht en extra pijlen. Proef 3
geeft daarnaast een signaal voor het gevecht. De FPS- en stabiliteitsdoelen
zijn daarmee nog niet aangetoond.

## Extra vergelijking op dezelfde emulator

Na een nieuwe start en een veldproef draaiden beide APK's direct na
elkaar, zonder opstartmetingen. De oude versie kwam eerst. De vier
swapmetingen bleven onder 0,32 MiB. De host had bij de oudere versie
4,62 en 12,17 procent geheugendruk en bij de nieuwe 3,94 en 7,82 procent.

| APK | Stad (FPS) | 2D (FPS) | Eerste overgang (ms) | Mediaan drie overgangen (ms) | PSS stad (MiB) | Hoogste van acht (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fase 16 | 29,61 | 27,87 | 915,15 | 716,53 | 508,96 | 535,15 |
| Fase 17 | 29,05 | 28,59 | 566,25 | 489,23 | 522,06 | 551,05 |

De nieuwe versie opende alle drie de herhalingen sneller in deze extra
vergelijking. De langste frames waren wel langer. In de stad ging de
langste onderbreking van 269 naar 582 ms en in het gevecht van 154 naar
373 ms. De verschillende omstandigheden en de vaste volgorde laten
geen harde conclusie over de eerste overgang of het aantal haperingen toe.

## Controles en vervolg

Alle 62 Python-tests en 21 gerichte Godot-controles slaagden. De test
voor coöp controleert nu de bestaande aanroep voor een voorbereid
gevechtsscherm. De controles voor de immersieve indeling, dubbele
gevechten, herhalingen en de immersieve herhaling meldden bij afsluiten
achtergebleven objecten. Enkele ongeldige UID's vielen terug op het
bestandspad. De veldproeven hervatten na Home in hetzelfde proces.

De metingen gaan over offline herhalingen zonder account. Ze meten geen
netwerkverkeer, volledige online gevechten of thermische belasting op
een echte telefoon. Er is geen nieuwe duurproef of volledige browsertest
uitgevoerd. Herhaal de vergelijking op een rustige host met omgekeerde
volgorde en meet de eerste overgang apart. Controleer in een langere
sessie ook de groei van het lettertypegeheugen na herhaald gebruik
van de chat in verschillende talen.
