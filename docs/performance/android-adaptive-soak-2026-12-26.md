# Galaxy S25 Ultra met automatische 3D-kwaliteit

Op 26 december 2026 hield de Galaxy S25 Ultra (SM-S938B, API 37,
Adreno 830) in de vaste bosarena 60 FPS vast. Het advies 3D Gemiddeld
bleef actief. Android meldde bij alle 122 hostmetingen en alle 40
venstereinden warmtestatus 0. De regeling verlaagde bij geen van de
1.200 controles de effecten, resolutie of FPS-limiet.

| Minuten | Gemiddelde FPS | Laatste batterijmeting |
| --- | ---: | ---: |
| 0–5 | 60,04 | 32,2 °C |
| 5–10 | 60,03 | 33,6 °C |
| 10–15 | 60,05 | 34,3 °C |
| 15–20 | 60,04 | 34,9 °C |

De eerste batterijmeting tijdens de meetvensters was 30,9 °C. De telefoon
laadde via de USB-kabel op van 42% naar 49%. De batterijtemperatuur nam
4,0 °C toe. De temperatuur van de behuizing is niet gemeten. Zonder
controlemeting onder dezelfde omstandigheden is het effect van de regeling
op warmte en verbruik onbekend.

## Meetmethode

De afzonderlijke ARM64-debugapp gebruikte de mobiele Vulkan-renderer, een
scherm van 2340×1080 en twee renderpasses van 1560×720 met 2× MSAA.
Na 30 seconden opwarming bleef dezelfde arena met Charizard en Dragonite
actief, met vaste camera, middaglicht, stilgezette animaties en wind.
Het gaat om een constante grafische belasting. Drukke steden, aanvallen,
downloads en langere speelsessies kunnen andere resultaten geven.

De game verwerkte 72.068 frame-intervallen in 1.200,32 meetseconden
(60,04 FPS). De totale duur inclusief werk tussen vensters was 1.204,12
seconden. Het laagste gemiddelde over 30 seconden was 59,90 FPS.
Het hoogste 95e percentiel van de frametijd per venster was 18,45 ms.
De meting gebruikt de engineklok. De teller meet geen schermverversingen.

## Herhalen en controleren

Volg de [USB-instructies](../android-quality-phone-smoke.md) met de
runneropties `--mode soak --soak-preset medium --adaptive`. De test gebruikt
het profiel Automatisch met een geaccepteerd advies Kwaliteit en Gemiddeld.
De sessieregeling ziet de testarena als een gevecht. Het reguliere spel,
accounts en de server voor diagnostiek blijven buiten de test.

De eerste poging stopte na zes vensters bij een mislukte lokale overdracht.
Alle cijfers hierboven komen uit de tweede poging. Een tijdelijke lokale
controle herstelde de USB-poortkoppeling als die verdween. Alle 40 rapporten
kwamen aan en de app bleef gedurende de meting op de voorgrond.
De controle op pauzeren, hervatten en uitschakelen van diagnostiek slaagde
na de meting. De app en poortkoppeling zijn verwijderd.

De lokale resultaten staan in slot-b onder `.tmp/thermal-soak/run2/`.
De testapp is gebouwd vanaf `f3213b0dd` met de aanpassingen voor deze proef.
De SHA-256 van het APK-bestand is
`9afa9a3f87c61a7a475dd193cc04642df70cb79af3748c04f73fda20d329f50d`.
