# Geheugen en hergebruik van de tas en het gevechtsscherm

## Keuze voor de client

Desktop en browser houden ongewijzigde vakjes in het tasraster als de
speler een voorwerp krijgt, verliest of wegfiltert. De client vergelijkt
het hele voorwerp, inclusief de gegevens van een lening. Alleen een ander
aantal kan in hetzelfde vakje worden bijgewerkt. Bij andere wijzigingen
verwijdert de client eerst het oude vakje en maakt hij een nieuw vakje
met de actuele afbeelding, tekst en invoeracties. De overgebleven
vakjes schuiven in de juiste volgorde.

Bij het opnieuw openen van de tas blijft het raster tijdens de aanvraag
verborgen. Als de selectie daarna verandert, past de client de randen
van de betrokken vakjes aan. Een andere taal of een andere genderkeuze
voor de afbeeldingen vereist nog steeds een volledige opbouw. Nieuwe
vakjes volgen het bestaande tijdsbudget per frame. Bij een nieuwe
zoekopdracht of het sluiten van de tas vervallen oude opdrachten.
De Android-client behoudt zijn eigen opbouw en gefaseerde verwijdering.

## Lokale browserproef

Getest op basis van `74eff31ed` met Godot 4.6.2 in Chromium op
1280 × 720 met SwiftShader. De offline QA-export gebruikt dezelfde
clientcode in twee nieuwe tabbladen, zonder account of spelserver.
Het eerste tabblad forceert telkens een volledige herbouw. Het tweede
gebruikt de nieuwe code. Daarna opent elk tabblad 24 keer een leeg
gevechtsscherm met de teaminfokaart. Alleen in het tweede tabblad
blijft dezelfde scène tussen deze openingen verborgen in de scèneboom.
De werkelijke client blijft de gevechtsscène vrijgeven.

### Tas in de releasebuild

De proef begint met 120 voorwerpen. Er komt twaalf keer één geleend
voorwerp bij dat telkens weer verdwijnt. De tijd loopt vanaf de
rasterupdate tot alle vakjes zijn toegevoegd, inclusief het wachten
op volgende frames bij gespreide opbouw. Het laden van de inventaris
via het netwerk en het tekenen van het laatste frame vallen erbuiten.

| 24 wijzigingen | Volledig opbouwen | Vakjes hergebruiken |
| --- | ---: | ---: |
| Nieuwe vakjes na de eerste opbouw | 2.892 | 12 |
| Mediane tijd per wijziging | 661,95 ms | 3,25 ms |
| 95e percentiel | 739,90 ms | 4,80 ms |
| WebAssembly-capaciteit na de laatste wijziging | 313,25 MiB | 313,25 MiB |

Deze meting geldt voor een kleine wijziging in een grote inventaris.
Bij een lege tas of het wisselen tussen twee categorieën zonder overlap
blijft het nodig om alle zichtbare vakjes op te bouwen.

### Gevechtsscherm in de releasebuild

| 24 keer openen | Opnieuw opbouwen | Verborgen bewaren |
| --- | ---: | ---: |
| Mediane tijd voor het aanmaken of tonen | 110,75 ms | 1,20 ms |
| Knooppunten na sluiten | 419 | 1.227 |
| Godot-textuurteller na sluiten | 22,28 MiB | 40,95 MiB |
| WebAssembly-capaciteit na sluiten | 375,94 MiB | 313,25 MiB |

Bij beide varianten was de gevechtsscène al geladen als PackedScene.
Na het definitief vrijgeven van het scherm telden beide tabs 419
knooppunten, nul losse knooppunten, 725 resources en 22,28 MiB aan
texturen. WebAssembly houdt eerder gereserveerde capaciteit vast. Die
capaciteit zegt niet hoeveel ruimte levende objecten gebruiken. Het
verborgen scherm houdt 808 extra knooppunten en 18,67 MiB aan texturen
vast tussen gevechten. De proef test ook geen overdracht van spelers,
tegenstanders of acties naar een volgend gevecht.

## Vijftien minuten in de releasebuild

De [gecombineerde proef](browser-session-memory-2026-12-14.md) met
96 verschillende animaties, kaartwissels, tas en gevechtsschermen
voltooide 88 rondes in één tab. Deze proef forceert nog steeds drie
volledige rasteropbouwen per ronde om de belasting uit het eerdere
onderzoek te behouden. Het effect van gedeeltelijke updates is apart
gemeten in de proef van 24 wijzigingen.

Na het opruimen werden in alle 88 rondes dezelfde waarden gemeten.

| Teller | Waarde |
| --- | ---: |
| WebAssembly-capaciteit | 375,94 MiB |
| Godot-textuurteller | 157,72 MiB |
| Geschatte RGBA-omvang van de animatiecache | 95,61 MiB |
| Knooppunten | 419 |
| Verweesde knooppunten | 0 |
| Godot-objecten | 5.878 |
| Resources | 628 |

De mediaan van de actieve rondetijd was 4,08 seconden voor de eerste
tien rondes en 3,26 seconden voor de laatste tien. Er was geen
aanhoudende vertraging zichtbaar. De systeembelasting varieerde
tijdens de proef, onder meer door een parallelle lokale debugexport.
De rondetijd omvat ook wachten op frames.

De releasebuild gaf nul terug voor MEMORY_STATIC en MEMORY_STATIC_MAX.
De eerder gemeten groei van 22,67 MiB in de debugbuild kan met deze
tellers dus niet worden bevestigd of uitgesloten in de releasebuild.
De meting van de WebAssembly-capaciteit gebruikt de bestaande meetcode
uit de webshell. De JavaScript-heap volgens Chromium ging van 12,23 naar
33,87 MiB met een piek van 36,75 MiB. Dit omvat meetcode en hangt af
van het moment waarop Chromium ongebruikte objecten opruimt. Er is
geen geforceerde garbage collection gebruikt. Deze tellers mogen niet
worden opgeteld om het fysieke geheugengebruik te bepalen.

## Controle met de debugbuild

In de afzonderlijke proef met 24 taswijzigingen meet MEMORY_STATIC
het verschil tussen het gevulde raster vóór de eerste wijziging en
hetzelfde raster na de laatste wijziging. Volledig herbouwen gaf
+928.624 bytes, hergebruik +992 bytes. Na het vrijgeven van de tas
stond de teller op 121,10 respectievelijk 120,22 MiB. De piekwaarde
bleef in beide tabbladen tijdens deze proef op 261,85 MiB. Dit
ondersteunt de keuze om minder vaak vakjes aan te maken. Het is geen
volledige verklaring voor de groei tijdens een gemengde sessie.

Ook in de debugbuild daalden de aantallen na het vrijgeven van de
panelen tot 419 knooppunten en nul verweesde knooppunten. De acht
gerichte Godot-controles slaagden. Bij het afsluiten van
`pokemon_summary_skins_check.gd` meldde Godot één SceneTreeTimer.
Dezelfde melding verscheen met de oorspronkelijke versie van
`ui_overlay.gd` uit `74eff31ed`.

## Herhalen

Gebruik een toegewezen slot met de lokale geanimeerde sprites, Godot
4.6.2, de webtemplates, Playwright en Chromium. Voer deze opdrachten
uit vanuit de gamemap. Hier is slot-a het voorbeeld.

```sh
ops/worktrees/slot-env slot-a -- python3 .worktrees/slot-a/frontend/tools/export_battle_entry_web_qa.py \
  --platform web --suite web-performance --web-release --output .worktrees/slot-a/.tmp/release-ui
python3 -m http.server 18957 --bind 127.0.0.1 --directory .worktrees/slot-a/.tmp/release-ui
```

Gebruik in een tweede terminal dezelfde lokale export voor de proeven.
Stel NODE_PATH in als Playwright buiten de projectmap is geïnstalleerd.

```sh
export POKEAETHER_WEB_PREVIEW_URL=http://127.0.0.1:18957
node .worktrees/slot-a/frontend/tests/web_panel_reuse.cjs
node .worktrees/slot-a/frontend/tests/web_ui_memory_soak.cjs session 15
```

Laat voor de debugmeting `--web-release` weg, kies een aparte uitvoermap,
serveer die lokaal en herhaal de eerste Node-opdracht. De uitvoer vermeldt
of de browser een debug- of releasebuild uitvoerde.
