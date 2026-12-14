# Gevechten openen en kaarten opbouwen

## Wijzigingen

De client laadt de vier terreineffecten pas wanneer ze zichtbaar worden.
Bij verbergen komt de verwijzing naar de afbeelding weer vrij. Een gewoon
gevecht krijgt beide platforms van de gekozen omgeving. Co-op houdt het
standaardplatform. Op desktop delen de vang- en oproepanimatie dezelfde
achtergrondtaak. De browser laadt de balafbeelding nog steeds direct en
kan bij het eerste gebruik van een terreineffect kort moeten wachten.

Bij de opbouw van kaartlagen doorloopt de client de oorspronkelijke lijst
van tegels om nieuwe groepen te vinden. De eerste overlappende grasrij
bepaalt de minimumdiepte. Rijen met hetzelfde raster gebruiken daarvoor
een tijdelijke tabel per kaartopbouw. Bij verschillende rasters blijft de
client per rij de coördinaten omrekenen. In Cerulean wordt elke grondtegel
één keer bezocht en wordt de uitkomst per tegeltype hergebruikt.

## Desktopmeting

Linux, Godot 4.6.2, Forward+, NVIDIA RTX 3070 Laptop, 1280 × 720,
VSync uit, limiet 60 fps, offline in 2D. Vergelijking met `534626274`.
Alle tijden zijn medianen van vier metingen in milliseconden.

| Onderdeel | Voor | Na |
| --- | ---: | ---: |
| Gevechtsscène toevoegen aan de scèneboom | 121,0 | 28,1 |
| Watermasker van Cerulean | 14,0 | 5,9 |
| Diepte van objecten in Cerulean | 22,4 | 17,0 |
| Diepte van objecten in Viridian Forest | 8,6 | 4,9 |
| Diepte van objecten op Route 1 | 46,4 | 40,8 |
| Diepte van objecten in Pewter | 30,0 | 19,7 |

De eerste twee openingen dienden om op te warmen en trage knooppunten
te vinden. De volgende vier meten alleen `add_child` van de al aangemaakte
scène en apart het watermasker. Het laden van de omgeving, het voltooien
van achtergrondtaken, netwerkverkeer en de tijd tot de eerste actie vallen
buiten de meting. De kaarten gebruiken de gegenereerde visuele scènes
zonder NPC's. De tijd voor objecten omvat het indelen van de bovenste
kaartlagen nadat de gras- en decoratierijen zijn opgebouwd. Alle zestien
vergelijkingen gaven dezelfde aantallen lagen en dezelfde controlesom
over laagnamen, tekenvolgorde, zichtbaarheid en tegelgegevens. Het
watermasker bevatte telkens 826 cellen. Vooral de metingen op Route 1
varieerden tussen runs. Deze kleine steekproef geeft een indicatie.

## Herhalen

Voer in een toegewezen frontendslot via `slot-env` de volgende proef uit.

```sh
godot --resolution 1280x720 --disable-vsync --max-fps 60 --script res://tests/desktop_transition_benchmark.gd
```

Gebruik dezelfde proef aan beide kanten van een vergelijking. Laat voor
de eerste twee onderdelen de regels met `warmup=true` weg. Vergelijk
voor de kaarten alle vier regels per kaart. De browsercontrole met de
lokale QA-export `web-performance` en Chromium met SwiftShader controleert
het gedrag van de gevechtsscène apart van de geheugenmetingen. De
desktopcijfers gelden alleen voor de genoemde testmachine.

## Gedragscontroles

De browsertest (`node tests/web_ui_memory_soak.cjs 1`) voltooide vijf
cycli in de proef van één minuut. Na opruimen waren er telkens 419
knooppunten, nul losse knooppunten en 624 resources. Het testpakket
werd één keer opgehaald. Daarna controleerde de test het openen van
een gevecht, de platforms van het stadion, het opnieuw tonen van
een terreineffect en de gedeelde balafbeelding. Deze korte proef geeft
geen uitsluitsel over het geheugengebruik tijdens langere sessies.

De desktopproeven omvatten verder het wisselen tussen Cerulean en
Pewter tijdens het uitfaden, twee 2D-replays, de co-opplatforms en
de 3D-intro met lokale testmodellen. Bij de 3D-proef zijn ook een
gewijzigde startkeuze en het annuleren van de voorbereiding getest.
