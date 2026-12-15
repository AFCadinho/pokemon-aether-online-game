# Fase 25 — Geheugen van de gedeelde Android-chat

**De geheugengroei na twee reeksen gemengde chatberichten daalde
gemiddeld van 24,76 naar 8,33 MiB.** Dat scheelt 16,43 MiB (66%) bij
dezelfde 120 berichten. Het gaat om de groei van het proces tijdens de
chatproef. De volledige app kwam bij het openen van de inventaris in een
van de twee aangepaste proeven nog boven de doelgrens van 500 MiB.

## Wat verandert er voor spelers?

De laatste 120 berichten blijven beschikbaar. Voor gewone tekstberichten en
systeemmeldingen bewaart Android de inhoud en de gemeten hoogte. De game
maakt de tekstvelden en de bediening van spelersnamen aan zodra ze in of
vlak bij het zichtbare gebied komen. Ze verdwijnen weer als ze verder weg
liggen. De laatste twaalf zichtbare regels blijven opgebouwd zodat de chat
naar het einde van een nieuw bericht kan scrollen. De marge rond het
zichtbare gebied is 128 pixels in de interface.

Vertaalde berichten, bijlagen en berichten met speciale opmaak houden hun
bediening. Dat beschermt de gekozen vertaling en lopende aanvragen. De
besparing hangt dus af van het soort berichten dat spelers ontvangen.
Privégesprekken houden hun eigen geschiedenis. Op desktop en in de browser
blijft de chat alle regels opbouwen.

## Proefopzet

In [fase 24](android-menu-memory-2026-12-15.md) kostte het vullen van de chat
mediaan 21,79 MiB extra procesgeheugen. Een lokale proef met Godot zonder
beeldweergave liet al 21,99 MiB extra statisch geheugen zien voor 120 lege
`RichTextLabel`-velden. Die teller gaf richting aan de optimalisatie. Voor
de vergelijking hieronder gebruiken we uitsluitend Android-proces-PSS.

De referentie is frontend `85173b31c` met dezelfde uitgebreide meetproef.
Beide APK's gebruiken de release-engine van Godot 4.6.2 in een offline
testomgeving. De Android 13-emulator heeft twee virtuele x86_64-kernen,
2 GiB RAM en 1280 × 720 pixels. Vulkan Mobile gebruikt de RTX 3070 Laptop
van de host. Elke proef begint in een nieuw proces met Performance, 30 FPS,
25 gesimuleerde spelers in Cerulean en drie gevechtsherhalingen in 2D.

De [chatmeting](android-validation.md#geheugen-per-menu) begint voor de
menu's met dezelfde 120 regels als in fase 24, waarvan 117 gewone
systeemmeldingen. Vervolgens komen er twee keer 120 berichten bij, tien per
frame. Elke reeks bevat 60 gewone spelersberichten, 30 systeemmeldingen,
10 waarschuwingen, 10 vertaalde berichten en 10 berichten met een bijlage.
Na elke reeks blijven er 120 regels over. De proef controleert ook het
oudste bericht na terugscrollen. De menureeks gaat verder met gemengde chat.

## Vergelijking

Alle geheugenwaarden zijn in MiB. Begin is de PSS vlak voor het vullen van
de chat. Systeem, mix 1, mix 2 en boven zijn toenames ten opzichte van dat
begin. Piek en einde zijn absolute waarden voor de menureeks. De FPS zijn
gemeten in de stad en tijdens de gevechten, voordat de chat werd gevuld.

| Proef | Begin | + Systeem | + Mix 1 | + Mix 2 | + Boven | Piek | Einde | FPS stad | FPS gevecht |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| ab1 oud | 421,06 | 16,25 | 23,01 | 23,13 | 23,13 | 494,60 | 492,12 | 30,10 | 30,16 |
| ab2 nieuw | 444,76 | 4,81 | 7,54 | 7,68 | 8,56 | 500,93 | 494,86 | 30,10 | 30,14 |
| ab3 nieuw | 441,20 | 4,48 | 8,96 | 8,99 | 9,89 | 499,48 | 495,57 | 30,10 | 30,16 |
| ab4 oud | 441,97 | 21,78 | 26,32 | 26,39 | 26,39 | 517,27 | 514,72 | 30,09 | 30,18 |

De beginstanden verschilden ruim 23 MiB. Daarom vergelijken we per proef
de groei vanaf het eigen beginpunt. De gemiddelden zijn berekend met de
onafgeronde waarden van twee proeven per versie. Bij terugscrollen naar
boven bleef de besparing gemiddeld 15,54 MiB. Twee proeven per versie geven
een eerste indicatie van de winst op deze emulator.

De twee volle reeksen hielden elk 130 opgemaakte tekstvelden actief in
de referentie en 40 in de aangepaste versie. De bijlagen gebruiken meer
dan één veld. Het aantal extra Godot-nodes daalde van 966 naar 375.
Na terugscrollen naar boven waren er 49 tekstvelden en 436 extra nodes.
De laatste twaalf regels staan dan nog klaar voor de terugweg. Voor de
eerste reeks met vooral systeemmeldingen daalde het aantal tekstvelden
van 121 naar 13.

## Controles en grenzen

77 Python-tests en negen gerichte Godot-controles slaagden. De proef
`startup_lazy_popups_check.gd` met `-- --chat-window` simuleert de
Android-functie lokaal en controleert lange berichten, kanaalfilters,
afzendergegevens, verborgen chat, vertaalkeuzes en het verwijderen van
oude regels. Een extra lokale proef scrolde vier keer door 120 berichten
van verschillende lengte. Alle berichten kwamen in beeld en bij de
meetpunten waren er geen lege zichtbare regels. De eerste keer dat een
lang bericht wordt opgemaakt, kan de lengte van de schuifbalk veranderen.
De losse controles voor vertaalmodus en schermindeling meldden bij
afsluiten achtergebleven ObjectDB-instanties. Beide waarschuwingen waren
ook reproduceerbaar met de oorspronkelijke code.

De vier vergelijkingsproeven leverden een volledig rapport zonder
scriptfouten. Een eerdere, afgebroken proef met een verkeerd getypeerde
lege bijlagenlijst in de test telt niet mee. De offline APK geeft
waarschuwingen over een ongeldige UID, ontbrekende muziek en ontbrekende
aanmelding.

De strenge analyse gaf bij alle vier de proeven code 2. Het tekenen van het
eerste gevechtsbeeld en de eerste weergave van de PvP-ruimte overschreden
100 ms. Tijdens de gemeten speelvensters in de stad en de gevechten bleef
ieder frame onder 50 ms. De hoogste menumeting viel alle vier de keren bij
de eerste opening van de inventaris. Dat is een reden om de piek daar
verder uit te splitsen. Geheugen van eerder geopende menu's kan meetellen.

De proef meet geen opstartpiek, langdurige sessie of scrollprestaties op
een fysieke ARM-telefoon. De resultaten voorspellen dus geen gegarandeerde
30 FPS of geheugenlimiet op een toestel met 3 à 4 GB RAM.
