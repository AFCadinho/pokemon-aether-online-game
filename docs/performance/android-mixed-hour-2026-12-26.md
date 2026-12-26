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
