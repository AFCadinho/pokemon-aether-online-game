# Geheugen tijdens langere browsersessies

## Aanleiding

De bestaande proef met een lege spritecache liet na twaalf rondes per
onderdeel steeds 419 knooppunten en nul losse knooppunten zien. Het
aantal resources bleef binnen de afzonderlijke reeksen gelijk op 450
voor het gevechtsscherm en 624 voor de tas of de combinatie. Dat zegt
weinig over een speler die onderweg veel verschillende tegenstanders ziet.

De browser bewaarde maximaal 96 geanimeerde spritesheets, ongeacht
hun afmetingen. Nu geldt ook een grens van 96 MiB voor de geschatte
RGBA-omvang. Godot telt per animatie één atlas als breedte × hoogte × 4.
De minst recent gebruikte animaties verdwijnen als eerste. Vooruitladen
met voorrang voor het volgende gevecht vernieuwt de laatste toegang.
Speculatief vooruitladen op de kaart doet dat bij een al aanwezige
animatie niet.

De waarde van 96 MiB is een eerste keuze. De [eerdere routeproef](../browser-memory-baseline.md)
kwam uit op 36,71 MiB voor 52 spritesheets. De grens laat ruimte boven
die waarde en beperkt de kosten van grotere exemplaren. Een verdrongen
animatie kan later opnieuw moeten worden opgehaald en gedecodeerd.
Actieve sprites behouden hun eigen verwijzing. De grens geldt uitsluitend
voor herbruikbare animaties in de service. De desktoplimiet van 96 stuks
en de Android-profielen blijven gelijk.

## Meetmethode

De lokale Godot-debugexport draait in één Chromium-tab op 1280 × 720
met SwiftShader. Playwright onderschept uitsluitend lokale aanvragen en
blokkeert externe adressen. De proef gebruikt dezelfde 96 gelijkmatig
gekozen vooraanzichten als de Android-geheugenproef. Beide metingen
gebruiken de daadwerkelijke JSON- en PNG-bestanden, de HTTP-laadroute
en de decoder van de client. Na elke acht animaties krijgt de eerste
animatie weer voorrang voor het volgende blok.

Eerst draait de proef met alleen de aantalsgrens. Daarna leegt ze de
spritecache en herhaalt ze dezelfde reeks met het nieuwe budget. Deze
vergelijking meet wat de service na het laden vasthoudt. De afzonderlijke
metingen delen dezelfde tab en de piekwaarde van de allocator. De
RGBA-schatting en de textuurteller overlappen en kunnen niet bij elkaar
worden opgeteld om het totale browsergeheugen te bepalen.

Daarna blijft de cache gevuld. Elke ronde wisselt tussen de visuele
kaartscènes van Pewter City en Route 1, opent een gevecht met de
eerste animatie, het stadion en een terreineffect, bouwt drie keer
de tas met 120 voorwerpen op en opent het gevechtsscherm met de
teaminfokaart. De proef wacht na opruimen twee frames en vult de
ronde zo mogelijk aan tot tien seconden. De gemeten werktijd omvat
het wachten op frames binnen de ronde en sluit de aansluitende
rusttijd uit. De proef gebruikt geen spelersaccount, gevechtsserver,
NPC-logica of externe netwerkverbinding.

## Na 96 verschillende animaties

| Teller | Alleen aantalsgrens | Met geheugenlimiet |
| --- | ---: | ---: |
| Herbruikbare animaties | 96 | 46 |
| Geschatte RGBA-omvang in MiB | 199,36 | 95,61 |
| Godot-textuurteller in MiB | 273,53 | 135,23 |
| Objecten in Godot | 8.448 | 5.478 |
| Verweesde knooppunten | 0 | 0 |

De grootte van de animaties bepaalt hoeveel er in de cache passen.
De berekening van het budget houdt geen rekening met extra ruimte
voor bijvoorbeeld mipmaps en gegevens van de grafische driver.

## Vijftien minuten in dezelfde tab

De proef voltooide 90 rondes. De browser haalde het testpakket één keer
op. Elk animatiebestand werd precies twee keer opgevraagd, eenmaal voor
elk cachebeleid. Geen van de 90 volgende rondes had nog een aanvraag
voor de eerste animatie nodig. Steeds waren alle wachtrijen leeg na het
opruimen. De cache bleef op 46 animaties en 95,61 MiB.

| Teller na opruimen | Eerste ronde | Laatste ronde | Hoogste waarde |
| --- | ---: | ---: | ---: |
| Knooppunten | 419 | 419 | 419 |
| Verweesde knooppunten | 0 | 0 | 0 |
| Godot-objecten | 5.878 | 5.878 | 5.878 |
| Resources | 628 | 628 | 628 |
| Godot-textuurteller in MiB | 157,72 | 157,72 | 157,72 |
| Godot MEMORY_STATIC in MiB | 144,49 | 167,16 | 167,16 |
| Gebruikte JavaScript-heap in MiB | 12,61 | 31,29 | 39,66 |

De piekteller van Godot bleef vanaf de eerste ronde op 286,94 MiB.
De proef dwong geen garbage collection af. De JavaScript-heap omvat ook
meetcode. Geen van de tellers meet al het fysieke geheugen van de tab.

De mediaan van de actieve rondetijd was 4,25 seconden over de eerste tien
rondes en 3,83 seconden over de laatste tien. Het 95e percentiel over
alle rondes was 4,60 seconden. De eerste ronde duurde 14,37 seconden.
De proef liet geen aanhoudende vertraging zien. De belasting van de
gedeelde machine wisselde. Tijdens een deel van de proef draaiden ook
andere tests en een lokale export. Deze tijden meten een volledige reeks
handelingen met softwarematige rendering. Ze voorspellen geen laadtijden
voor spelers.

## Waar stijgt de geheugenteller?

In de gecombineerde proef steeg MEMORY_STATIC tussen de eerste en
laatste meting met 22,67 MiB. De grootste stappen vielen in ronde 4,
8, 16, 32 en 63. Kleinere stappen van 65.600 of 82.000 bytes kwamen
vaak voor. De aanvullende browserproef zonder gevulde spritecache
draaide vijf reeksen van twaalf rondes in één tab. Binnen iedere reeks
bleef het aantal objecten gelijk.

| Onderdeel in uitvoervolgorde | Verschil MEMORY_STATIC tussen ronde 1 en 12 in bytes |
| --- | ---: |
| Gevechtsscherm met teaminfokaart | +461.000 |
| Tas | +1.474.720 |
| Tas en gevechtsscherm | +1.965.920 |
| Visuele kaartscènes | +22.176 |
| Stadion en terreineffect | +16.400 |

De reeksen delen dezelfde allocator en hebben geen vaste pauze tussen
rondes. De verschillen zijn afhankelijk van de volgorde. De grootste
sprongen doen denken aan de [eerdere proef met lege Control-elementen](desktop-memory-2026-12-14.md).
Dit verklaart niet alle groei. De metingen tonen geen opeenstapeling
van spritesheets of achtergebleven knooppunten aan. Een vervolgproef
kan dezelfde route in een releasebuild vergelijken met een variant
waarin de tas tijdens de sessie gemonteerd blijft.

## Herhalen

Gebruik een toegewezen slot met de lokale geanimeerde sprites, Godot
4.6.2, Chromium en Playwright. Start vanaf de gamemap de lokale
QA-export en server. Onderstaande opdrachten gaan uit van slot-a.

```sh
ops/worktrees/slot-env slot-a -- python3 .worktrees/slot-a/frontend/tools/export_battle_entry_web_qa.py \
  --platform web --suite web-performance --output .worktrees/slot-a/.tmp/browser-session
python3 -m http.server 18956 --bind 127.0.0.1 --directory .worktrees/slot-a/.tmp/browser-session
```

Voer de proeven in een tweede terminal na elkaar uit. De duur in
minuten komt na `session`. Gebruik `NODE_PATH` als Playwright buiten
het project is geïnstalleerd.

```sh
export POKEAETHER_WEB_PREVIEW_URL=http://127.0.0.1:18956
node .worktrees/slot-a/frontend/tests/web_ui_memory_soak.cjs session 15
node .worktrees/slot-a/frontend/tests/web_ui_memory_soak.cjs isolate
```

De metingen zijn gedaan op basis van `141b1cc17`, voorafgaand aan de
integratie van de parallelle Android-chatwijzigingen. De aparte reeksen
voor kaart en omgeving zijn na de start van de duurproef toegevoegd.
