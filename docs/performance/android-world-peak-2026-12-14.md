# Fase 20 — Geheugenpiek bij het laden van de Android-wereld

De hoogste interne geheugenstand ontstaat al tijdens het laden van het
script van de wereldinterface. De stad en de 25 andere spelers zijn dan
nog niet in beeld. Door de code voor de PvP-ruimte later te laden daalt
die piek met **5,90 MiB (1,6%)**. Het doel van minder dan 500 MiB voor het
hele Android-proces blijft buiten bereik.

## Wat er verandert

In [fase 19](android-chat-battle-2026-12-14.md) bouwde Android de
PvP-ruimte al pas bij de eerste opening. Godot moest de code daarvoor
wel tegelijk met de rest van de wereldinterface compileren. Veertien
functies voor de indeling van de ruimte, de ranglijst, beloningen en
AI-sparring staan nu in `ui_overlay_pvp.gd`. De interface laadt dit script
bij de eerste opbouw. Ze blijft eigenaar van de bedieningselementen en
signalen. De wachtrij, meldingen en aftelklok blijven direct beschikbaar.
Desktop en browser houden hun bestaande tijdstip van opbouw.

Een eerdere proef verplaatste circa 9.500 regels naar een basisklasse
die vóór de interface werd geladen. De interne piek kwam in beide
proeven op 361,83 MiB uit, tegen 361,46 MiB in de referentie. Die
variant is vervallen.

## Vergelijking

De basis is frontend `74eff31ed`. De referentie bevat dezelfde
meetpunten bij het opstarten. De [offline proef](android-validation.md)
gebruikt `--startup-memory world` en een nieuw proces per meting op
dezelfde Android 13-emulator. De debug-APK draait met Godot 4.6.2,
2 GiB RAM, twee virtuele x86_64-kernen, 1280 × 720, Vulkan Mobile,
Performance, 2D en een limiet van 30 FPS. De host gebruikt een
RTX 3070 Laptop. Na binnenkomst in Cerulean City volgen drie
gevechtsherhalingen en controles van de menu's.

Alle geheugenwaarden zijn in MiB. Godot meldt de hoogste interne stand
tot aan de interfacescène. Voor PSS en swap geeft de tabel afzonderlijke
maxima uit de ADB-steekproeven tot aan de stad. Stad is een momentopname
in de app. Host is het maximum van Linux `full avg10` in procenten.

| Volgorde | APK | Godot | PSS | Swap-PSS | Stad | Host |
|---|---|---:|---:|---:|---:|---:|
| 1 | Nieuw | 355,56 | 733,35 | 76,04 | 466,91 | 6,93 |
| 2 | Referentie | 361,46 | 615,68 | 0,36 | 505,82 | 5,03 |
| 3 | Referentie | 361,46 | 615,56 | 0,33 | 501,55 | 2,91 |
| 4 | Nieuw | 355,56 | 615,89 | 0,32 | 506,27 | 0,78 |

Bij alle vier de starts was de interne stand 111,48 MiB bij het begin
van de scriptlading. Na het laden bleef er 133,31 MiB over, tegen
133,61 MiB voorheen. De winst zit dus vooral in tijdelijk geheugen.
De PSS-steekproeven laten **geen daling van het totale procesgeheugen**
zien. De drie runs met nauwelijks swap lagen binnen 0,33 MiB van elkaar.
De eerste run had zowel de hoogste piek als de meeste swap. Daarmee is
ook de lage stadswaarde in die run geen bewijs van een besparing.

De ADB-meting kan korte pieken missen. Twee eerdere verkennende starts
van de referentie gaven 617,73 en 686,48 MiB. Bij de proef met de
basisklasse was de spreiding 572,09 tot 761,60 MiB, met 589,10 en
629,09 MiB voor de tussengelegen referenties. De hostbelasting en swap
liepen sterk uiteen. Die runs zijn buiten de tabel gehouden.

## Eerste opening en regressies

De eerste opening van de PvP-ruimte duurde 276 en 1.099 ms. Dat is
de hele aanroep voor het openen, inclusief de opbouw van de bediening.
Er is geen afzonderlijke tijdmeting van die aanroep in de referentie.
Het aandeel van de scriptlading is dus onbekend. De interne stand
steeg van circa 278 naar 294 MiB en bleef onder de opstartpiek.
De PSS na de opening was 561,98 en 560,85 MiB. Beide APK-runs
hergebruikten het venster bij de tweede opening.

De vier korte runs voltooiden alle scenario's. De strenge analyse gaf
viermaal code 2 voor geheugen en de eerste weergave van gevechten.
De nieuwe versie haalde 30,19 en 19,79 FPS in de stad en 28,61 en
28,94 FPS in 2D. De referenties haalden 29,36 en 30,09 FPS in de stad
en 28,18 en 29,83 FPS in 2D. De hostdruk liep na de opstartmeting van
de laatste run op tot 18,48% bij afsluiten. De invloed daarvan op de
stadsframes en de menuopening is onbekend. Deze korte runs met extra
ADB-metingen tonen geen stabiele 30 FPS aan.

Alle 68 gerichte Python-tests en 11 Godot-controles slaagden, waaronder
het laden en hergebruiken van vensters, de wachtrij, live meekijken,
lokalisatie, AI-sparring en gevechtsherhalingen. Godot meldde bij
enkele desktopcontroles ObjectDB-waarschuwingen bij afsluiten en
terugval op bestandspaden voor ongeldige UID's. De offline APK meldde
ook een ongeldige UID, ontbrekende muziek en ontbrekende aanmelding.
De metingen bevatten geen parallel ontwikkelde wijzigingen aan de tas.
Een fysieke telefoon, online PvP, de browser en een nieuwe duurtest
van 30 minuten vielen buiten deze proef.

Meet bij een volgende proef het laden van het script en de opbouw van
de bediening afzonderlijk in beide varianten. Controleer op een rustige
host of de eerste opening sneller kan zonder de opstartpiek te verhogen.
