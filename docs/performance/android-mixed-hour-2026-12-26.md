# Een uur met steden, gevechten en menu’s op de Galaxy S25 Ultra

## Bevinding

De gemiddelde snelheid in de laatste vijftien meetminuten bleef op het
niveau van het eerste kwartier. Android meldde bij alle 350 hostmetingen
en 120 venstereinden warmtestatus 0. De automatische regeling hoefde de
3D-resolutie tijdens deze proef niet te verlagen. De proef laat dus niet
zien hoeveel warmte de regeling op een zwaarder belast toestel bespaart.

| Meetminuten | Steden (FPS) | Gevechten (FPS) | Menu’s (FPS) | Laatste batterijmeting |
| --- | ---: | ---: | ---: | ---: |
| 0–15 | 60,05 | 59,22 | 28,86 | 32,4 °C |
| 15–30 | 60,05 | 59,43 | 28,83 | 32,4 °C |
| 30–45 | 60,06 | 58,98 | 29,09 | 32,5 °C |
| 45–60 | 60,06 | 59,42 | 28,90 | 32,7 °C |
| Hele sessie | 60,05 | 59,26 | 28,92 | 32,7 °C |

FPS is het aantal gemeten engine-intervallen gedeeld door de gezamenlijke
duur per onderdeel. Menu’s hebben een eigen limiet van 30 FPS. De eerste
batterijmeting binnen de meetvensters was 31,7 °C, de piek 32,9 °C.
De batterij was vol en de telefoon bleef aangesloten. Deze cijfers zijn
geen meting van de behuizing of het batterijverbruik.

Van de 80 gevechtsdelen haalden 78 gemiddeld minstens 58 FPS.
Het eerste haalde 56,02 FPS, met een frame van 279 ms tijdens Rock Slide.
Rond minuut 36 haalde één gevechtsdeel 51,98 FPS. Er was toen geen
warmtesignaal. De oorzaak is niet vastgesteld. Van 251 intervallen boven
50 ms vielen er 186 in menu’s, 65 in gevechten en geen in steden.

## Reikwijdte en herhaling

Gebruik de [USB-testopstelling](../android-quality-phone-smoke.md) met
`--mode soak --soak-preset medium --adaptive --mixed hour`. Gebruik
`--mixed probe` voor drie korte vensters. De test gebruikt een aparte
ARM64-debugapp op Vulkan Mobile en lokale USB-overdracht zonder account.
Een vaste bosarena met twee actieve renderpasses op 1560×720 bleef
geladen. Tijdens de stadsvensters was de arena aan het zicht onttrokken.

De proef wisselde 40 stadsvensters (20 per stad in Cerulean en Pewter)
af met 80 gevechtsvensters. In de steden bewoog de camera met 25
gesimuleerde spelers op de kaart. Dit is geen ingelogde wandeling met
live netwerkverkeer. De gevechtsvensters speelden samen 320 aanvallen
met effect en impact af. Elke ronde opende alle acht instellingenbladen.
De sectietijden omvatten de menuovergangen. De kaartopbouw tussen vensters
is buiten de FPS-cijfers gehouden.

## Datakwaliteit

Een eerste poging stopte na twaalf minuten door een afgebroken hostproces.
Alle cijfers komen uit de tweede, ononderbroken poging met één arena en
één app-proces. De app rapporteerde voltooiing zonder enginefouten en
de controle op pauzeren, hervatten en uitschakelen van diagnostiek slaagde.

**De strikte hostcontrole wees de run af.** De vensters met index 0 en 80
telden 29,999953 en 29,999960 seconden. De grens is 30 seconden per
venster. De oorspronkelijke rapportage blijft afgekeurd. Alle 120 unieke
rapporten zijn afzonderlijk vergeleken met de sectietellingen. Aantallen,
histogrammen, duur en intervallen boven 50 ms komen overeen. In totaal
zijn 207.541 intervallen en 3.600,817722 seconden gemeten, verdeeld over
3.632,68 seconden inclusief werk tussen vensters.

De meetlus keek aan het einde naar de actuele tijd, terwijl alleen de tijd
tot het laatste bemonsterde frame meetelde. De lus gebruikt nu die laatste
tijdstempel. De ondergrens is behouden. Deze correctie is lokaal getoetst.
De aparte aanpassing die de onthouden marge uitsluitend op de 3D-resolutie
toepast is ook lokaal getest. In de fysieke proef werd die marge niet actief.

Lokale bronbestanden staan onder `.tmp/thermal-soak/run4/` in slot-b.
De testapp is gebouwd vanaf `c0c7d979b` met de wijzigingen voor deze proef.
APK SHA-256 `334f0b3b9b8cd7ec09d07142b681f8152a655425726bb8a9ef94029b0db421a9`.

## Vervolgproef met hergebruik

De standaardproef bouwt voor elk gevechtsvenster een nieuw instellingenmenu
en een nieuwe animatierouter. Gebruik bij dezelfde opdracht `--reuse-battle`
om binnen één gevecht het menu en de router te bewaren. De eerste opening
telt nog steeds mee. De vier beschikbare aanvallen zijn bij de voorbereiding
bekend, zoals bij het openen van een regulier gevecht. Een tweede verborgen
effect is alleen mogelijk voor een bruikbare Rock Slide tijdens een bestaand
afgedekt laadframe op Medium of hoger, zonder actieve besparingsmaatregelen.

Twee verkennende metingen met dezelfde lokale APK op de S25 Ultra (basis
`b46a123c2`, APK SHA-256 `7948372217ed387aa4b231815417f34d15c4f5e6c22c1f8b0642b8887cea5259`)
leverden de volgende ruwe uitkomsten op. Beide dateren van vóór de wijziging
die de frameratelimiet direct na het sluiten van het menu bijwerkt.

| Eerste 90 seconden | Nieuwe instanties | Hergebruik en voorbereiding |
| --- | ---: | ---: |
| Langste frame tijdens eerste Flamethrower | 196,5 ms | 40,9 ms |
| Langste frame tijdens eerste Rock Slide | 264,5 ms | 33,1 ms |
| Frames boven 50 ms tijdens gevechten | 10 | 3 |
| Frames boven 50 ms in het menu | 4 | 3 |
| Frames boven 50 ms in de stad | 0 | 0 |

De tijden zijn één observatie per aanval met verschillende cachetoestanden.
De eerste proef miste de ontkoppeling van de laadkabel. De tweede stopte
na vijf vensters door een mislukte lokale USB-overdracht. Geen van beide
voldeed aan alle controles. Ze onderbouwen geen uitspraak over een heel
uur, een afname van het piekgeheugen of de accuduur.

Voor een aparte verbruiksmeting kan `--battery-probe` samen met
`--mixed probe --reuse-battle` worden gebruikt. Ontkoppel USB bij
`battery-unplug`, laat het 3D-gevecht zonder invoer op de voorgrond en
sluit USB weer aan bij `battery-reconnect`. Beide handelingen hebben een
venster van drie minuten. De app leest elke vijf seconden de resterende
lading uit Android. Het verschil tussen de eerste en laatste waarde in
`details.json` onder `battery` gedeeld door 1000 geeft het verbruik
in mAh tijdens tien minuten. De meetreeks omvat alleen het stilstaande
gevecht. Vergelijk uitsluitend met dezelfde schermhelderheid en opstelling.

## Aanvullende Android-controles

De offline Android 13-emulator met twee kernen, 2 GiB RAM en 1280 × 720
doorstond `advice`, `session` en `model-memory`. Met de GPU van de host
waren beide adviesreeksen volledig (24 intervallen) en bleef het advies
2D. Bij de eerdere softwareweergave liep de adviesmeting tegen de
tijdslimiet. De sessiecontrole testte pauzeren en hervatten en registreerde
bij stilstand een verlaging van 30 naar 15 fps. De geheugentest controleert
de modelcache en meet geen totaal procesgeheugen. Een emulator voorspelt
geen warmteontwikkeling of prestaties van een fysieke telefoon.
