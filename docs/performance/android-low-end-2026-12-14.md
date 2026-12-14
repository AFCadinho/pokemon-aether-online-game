# Fase 10 · Android op minder krachtige toestellen

De offline duurtest haalt 30 FPS en bleef bij alle 62 metingen onder
500 MiB proces-PSS. De 2D-herhaling mist het doel van 34 ms voor p95 met
3,52 ms. De hoogste PSS-meting laat slechts 9,44 MiB ruimte. Deze uitkomst
geeft geen garantie voor fysieke toestellen of een online sessie.

## Vergelijking met fase 9

De [herhaalprocedure](android-validation.md) gebruikt de ongewijzigde
[referentie van fase 9](android-validation-2026-12-14.md). De nieuwe build
is gebaseerd op development `596ed79ec`. Beide metingen gebruiken Godot
4.6.2, Android 13 x86_64 met 2 GiB RAM en twee virtuele kernen, 1280 × 720,
Mobile/Vulkan op de RTX 3070 Laptop van de host, frame pacing uit,
Performance, 2D en een limiet van 30 FPS. De offline debug-APK gebruikt
geen netwerk. De duurtest duurde 1.842,63 seconden inclusief overgangen.
De verkorte proeven zijn uitgesloten.

| Meetpunt | Fase 9 | Fase 10 |
| --- | ---: | ---: |
| PSS mediaan | 604,53 MiB | 399,27 MiB |
| Hoogste gemeten PSS | 682,32 MiB | 490,56 MiB |
| FPS stad met 25 bewegende spelers | 30,00 | 30,00 |
| FPS 2D-herhaling | 30,04 | 30,07 |
| Frames boven 50 ms in de stad | 2 van 40.530 | 1 van 40.530 |
| Frames boven 50 ms in gevecht | 474 van 13.528 | 3 van 13.553 |
| Frames boven 100 ms in beide vensters samen | 0 | 0 |
| Eerste offline stadsbeeld incl. testdata | 10,08 s | 9,60 s |
| Mediane kaartopbouw zonder uitfade | 988 ms | 993 ms |
| Mediane tijd tot de herhaling klaarstaat | 168 ms | 162 ms |

De nieuwe exacte p95 is 33,43 ms in de stad en 37,52 ms in de herhaling.
De oude histogramklassen eindigen nog steeds bij respectievelijk 34 en
50 ms. De langste intervallen waren 56,62 en 81,64 ms. Het gaat om
engine-intervallen tijdens spelen. De kaartopbouw en het openen van de
herhaling vallen buiten die vensters. De test herstart dezelfde korte
herhaling binnen elk gevechtsvenster van 15 seconden.

Het mediane PSS van de eerste en laatste tien metingen was 425,48 en
402,88 MiB. Ten opzichte van metingen 11–20 was de late groei 2,97 MiB.
De hoogste afzonderlijk gerapporteerde swap-PSS was 77,82 MiB. Na het
opruimen bleven steeds 421 nodes over, zonder verweesde nodes. Tussen
ronde 2 en 30 nam het statische Godot-geheugen 2,30 MiB toe en bleef
het textuurgeheugen gelijk.

## Verklaring en grenzen

- De Android-client bereidt de modelcatalogus en de 3D-aanvalspunten voor
  bij keuze van 3D. Bij terugkeer naar 2D vervallen de vaste verwijzingen.
  Geen van beide tabellen was bij de negen 2D-meetmomenten geladen.
  Android leest andere vertalingen dan de Engelse terugvaltaal op aanvraag.
  De gebruikte talen blijven beschikbaar gedurende de sessie.
- In de aparte geheugenproef daalde Godots statische geheugen na laden van
  het wereldscript van 286,42 naar 148,22 MiB en tijdens de eerste
  gevechtsscène van 301,56 naar 163,36 MiB. Daarvan verklaart de proef met
  alleen de gewijzigde 3D-tabellen circa 113,5 MiB. Het verschil in
  proces-PSS is mede afhankelijk van Android, hostbelasting en swap.
- Het gevecht werkt de teamweergave minder vaak dubbel bij. De knoppen
  hergebruiken hun opmaak als alleen HP of tekst wijzigt. De vergelijking
  omvat alle wijzigingen samen. Live beurten en langere online sessies
  vragen nog een praktijkmeting op een toestel met 3–4 GB RAM.

## Kaartovergang en inventaris

Bij een bevestigde kaartwissel op Android begint het lezen van de volgende
kaart tijdens de uitfade. De scène wordt pas geplaatst als het beeld is
afgedekt. Bij vier paren met Cerulean en Pewter daalde de mediaan van
1.984 naar 1.300 ms. Deze proef meet de uitfadetijd en het laden van de
resource samen. De kaartopbouw zelf bleef in de duurtest vrijwel gelijk.

Op Android mag de inventaris bij 30 FPS per frame maximaal tien vakjes
maken met een tijdsbudget van 10 ms in plaats van 6 ms. De volledige
opbouw varieert in de proef van itemvolgorde om hergebruik uit te sluiten.
Bij een ongewijzigde lijst of een gewijzigd aantal blijven de vakjes en
de bijbehorende bediening behouden.

| Mediaan per drie opbouwen, ms | Fase 9 | Fase 10 | Herhaling 1 | Herhaling 2 | Controle 60 FPS |
| --- | ---: | ---: | ---: | ---: | ---: |
| Eerste 15 vakjes | 78,78 | 72,15 | 60,64 | 51,97 | 74,50 |
| Alle 120 vakjes | 871,13 | 475,91 | 479,48 | 487,61 | 547,35 |
| Langste interval | 48,95 | 55,16 | 60,64 | 51,97 | 45,78 |

Alle zes volledige vervangingen van een gevuld raster bij 30 FPS hadden
een interval boven 50 ms, tot 86,09 ms. Bij de drie eerste opbouwen van
een leeg raster bleef dit uit. Een ongewijzigde lijst opnieuw verwerken
kostte 0,66–0,73 ms en één aantal aanpassen 0,45–0,56 ms. De volgende
stap is het afbreken van het oude raster apart meten en spreiden.

## Controles en vervolg

De strenge vergelijking gaf code 2 voor `battle` en `bag_open_ms`. De
eerste opening van het venster zonder de 120 testitems kostte 238,20 ms
tegen 71,42 ms in fase 9. Twee nieuwe processen maten 65,19 en 65,14 ms.
De uitschieter blijft in de oorspronkelijke vergelijking staan. De p95 van
de gevechten blijft een aandachtspunt voor een volgende meting.

Alle tien Android-deelproeven op de definitieve APK zijn voltooid. De app
hervatte na Home in hetzelfde proces en schakelde bij inactiviteit naar
15 FPS. De proef met 3D en terugschakelen naar 2D slaagde. De menu's
en stadsbeelden van Performance, Balanced, Quality en Ultra zijn bekeken.
Twee eerdere reeksen zijn onderbroken door het wegvallen van de emulator.
Een overgangsproef vlak na het opstarten verloor de activiteit. Deze
pogingen zijn uitgesloten en opnieuw uitgevoerd.

Op de host slaagden 49 Python-tests voor benchmarks en validatie en
gerichte Godot-controles van onder meer vertalingen, inventaris, teamvakjes,
toeschouwers, herhalingen, 3D-voorbereiding, doubles en co-op. De losse
desktoptest van de herhaling meldde bij afsluiten een ObjectDB-waarschuwing.
De Android-duurtest controleert apart dat de oude steden en gevechten na
elke ronde zijn vrijgegeven. De lokale Chromium-proef voor het openen van
gevechten slaagde op 1280 × 720 en 844 × 390.
