# Desktop en browser — afronding 15 december 2026

Alle zeven wijzigingen uit deze optimalisatieronde zitten in de lokale
frontendbranch `development`. De controles hieronder zijn gericht op
prestaties en gedrag. Ze geven geen releasecertificering.

## Resultaten per onderdeel

Elke rij vergelijkt één onderdeel binnen dezelfde proef. De tijden voor
onderdelen zijn geen totale laadtijden. De geheugentellers overlappen.

| Onderdeel en meetmethode | Voor | Na | Merge |
| --- | ---: | ---: | --- |
| [Desktop, eerste 15 van 120 tasvakjes bij 60 fps](desktop-web-2026-12-14.md) | 96,11 ms | 14,66 ms | `9f3113efc` |
| [Ongecomprimeerd webpakket van de debugproef](desktop-web-2026-12-14.md#browserpakket-voor-2d) | 260.752.756 bytes | 183.757.640 bytes | `d0a7c672c` |
| [Godot-geheugen met geopend 2D-gevecht op desktop, zonder beeld](desktop-memory-2026-12-14.md) | 340,0 MiB | 226,4 MiB | `d27ec623c` |
| [Desktop, camera-update tot tekenen van 200 stilstaande spelers bij 60 fps, mediaan](desktop-frame-stability-2026-12-14.md) | 6,54 ms | 3,84 ms | `534626274` |
| [Desktop, gevechtsscène toevoegen aan de scèneboom, mediaan](desktop-battle-transitions-2026-12-14.md) | 121,0 ms | 28,1 ms | `141b1cc17` |
| [Browser, geschatte omvang van de cache na 96 animaties](browser-session-memory-2026-12-14.md) | 199,36 MiB | 95,61 MiB | `74eff31ed` |
| [Browser, nieuwe vakjes bij 24 kleine inventariswijzigingen](browser-ui-reuse-2026-12-14.md) | 2.892 | 12 | `dc9d2de92` |

De eerste rijen van een nieuwe tas verschijnen eerder doordat de client
het werk over meerdere frames verdeelt. Bij 60 fps kwam het laatste vakje
in die desktopproef daardoor later beschikbaar, na 194,23 ms in plaats
van 96,11 ms. De browser bewaart hoogstens 96 herbruikbare animaties en
naar schatting 96 MiB aan RGBA-gegevens. Een verwijderde animatie kan
later opnieuw moeten worden geladen.

## Aanvullende controle met hardwareversnelling

De [lokale releaseproef](browser-ui-reuse-2026-12-14.md#herhalen)
is herhaald op 1280 × 720 met Chromium 158.0.8127.36. De WebGL2-context
van het spel meldde in beide tabbladen AMD Radeon Graphics via ANGLE,
radeonsi Renoir en OpenGL ES 3.2. Het ging om dezelfde lokale QA-export
als bij de eerdere SwiftShader-proef, met de wijziging uit `e67084fcb`.
De latere splitsing van de PvP-interface uit `ddae7f16b` zat daar nog
niet in.

| Tas met 120 voorwerpen en afwisselend één lening erbij of eraf | Volledig opbouwen | Vakjes hergebruiken |
| --- | ---: | ---: |
| Mediaan van 24 updates | 373,85 ms | 1,90 ms |
| 95e percentiel | 401,40 ms | 2,90 ms |
| Aangemaakte vakjes na de eerste opbouw | 2.892 | 12 |

De tijd loopt tot het laatste benodigde vakje aan het raster is toegevoegd.
Netwerkverkeer en de uiteindelijke schermweergave vallen buiten de meting.
Een verborgen gevechtsscherm hield ook hier 808 extra knooppunten en
18,67 MiB aan texturen vast. De client blijft het scherm vrijgeven.
Na het vrijgeven waren er in beide tabbladen nul losse knooppunten.

Start voor een herhaling de lokale server uit de releaseproef en voer
vanuit het toegewezen frontendslot de volgende opdracht uit met Playwright
beschikbaar voor Node.js.

```sh
POKEAETHER_WEB_PREVIEW_URL=http://127.0.0.1:18957 node tests/web_panel_reuse.cjs --hardware
```

Zonder de optie gebruikt de proef SwiftShader. Met de optie controleert
de proef de renderer van het spel in beide tabbladen en weigert hij een
ontbrekende renderer of een herkende softwarematige terugval.

## Controle na integratie

Op frontendversie `ddae7f16b` slaagden vier gerichte Godot-controles
zonder beeld. Het gaat om `bag_grid_reuse_check`, `desktop_web_performance_check`,
`startup_lazy_popups_check` en `remote_player_idle_check`. De opstartproef
controleert ook dat de desktop de PvP-interface eenmaal aanmaakt.

## Grenzen van de metingen

In de eerdere releaseproef met SwiftShader bleven de WebAssembly-capaciteit
en de Godot-textuurteller na opruimen alle 88 rondes op respectievelijk
375,94 en 157,72 MiB. De releasebuild gaf geen bruikbare waarde voor
MEMORY_STATIC. De eerdere groei van 22,67 MiB in een gemengde debugsessie
is dus niet volledig verklaard. De afzonderlijke tasproef liet bij
24 updates wel een kleinere stijging zien, van 928.624 naar 992 bytes.
Een test van cosmetische skins meldde bij afsluiten ook met de oorspronkelijke
interfacecode één resterende timer.

De praktijkmeting met hardwareversnelling betreft één Linux-machine.
De resultaten zijn niet getoetst op een aparte lichte computer of in
een online spelsessie.
