# Browser en desktop vergeleken op 15 december 2026

Deze vergelijking betreft de lokale webexport van frontend `120dcf4ac` met backend
`6a608db` en bijgewerkte tests. We vonden drie verschillen die spelers kunnen raken.
De vergelijking wijzigt geen spelcode, serverrechten of buildlimieten.

## Herstel na de vergelijking

De lokale proxy en de Pages-functie laten de vier hieronder genoemde aanvragen
nu door. De bestaande sessie- en rechtencontroles op de server blijven gelden.
Beide proxytests controleren ook of het rondenummer van de Celadon-wedstrijd
en de aanmeldgegevens van de toeschouwer behouden blijven.

Bij arrestatie en vrijlating verwerkt de browser nu de bestemming uit het
serverantwoord via `apply_authorized_teleport_state`. Het desktoppad blijft
`load_map` gebruiken. De aankomstdialoog zoekt de speler ook na de kaartwissel op.

Chromium doorliep met een lokaal testaccount het verplichte naamvenster, de
wereldstart, de arrestatie en de vrijlating. De eerdere waarschuwing over een
time-out bij het verversen van de verhaalgegevens verscheen opnieuw. De eerste
verhaalgegevens kwamen wel binnen. Het herstel van een eerdere naam slaagde via
de proxy en de accountservice. Die weigerde een tweede herstelpoging met HTTP 409.

Voor Celadon is de doorgifte via de gateway getest met een gesimuleerde
wedstrijdservice. De tests van de wedstrijdservice zelf controleerden onder meer
de openbare wedstrijdgegevens, toegang zonder sessie en de overgang van de
voorbeschouwing naar de wedstrijd. Een live wedstrijd is niet bijgewoond.

## Oorspronkelijke bevindingen vóór de reparatie

| Prioriteit | Functie | Bevinding | Acceptatiecriterium voor de reparatie |
| --- | --- | --- | --- |
| 1 | Verplichte naamswijziging en naamherstel | Het inlogvenster wacht op voltooiing van de verplichte wijziging. Beide browserproxies blokkeren de aanvraag en de twee routes voor herstel. Dit kan toegang tot de wereld verhinderen. De aparte betaalde naamswijziging komt door de proxies. | Een testaccount met de verplichting kan in Chromium de naam wijzigen en de wereld openen. Een gerechtigde speler kan een eerdere naam één keer herstellen. Test ook afwijzingen door de accountservice. |
| 2 | Thieving | De server verwerkt arrestatie en vrijlating. De client probeert de speler met `World.load_map` te verplaatsen. De webversie weigert deze aanroep voor beide bestemmingen. De lokale positie kan daardoor afwijken van de serverpositie. | Laat de client de bevestigde serverpositie verwerken via `apply_authorized_teleport_state`. Test aankomst, vrijlating, herverbinden en de gepubliceerde positie. Behoud de blokkade van vrije kaartwissels. |
| 3 | Toekijken in Celadon | De kijkknop van het tentoonstellingsbord gebruikt een route die beide proxies blokkeren. De afzonderlijke kijkroute voor AI Sparring komt wel door. | Een speler kan een actieve ronde bekijken via het bord. Controleer ook een verstreken ronde en de publieke toeschouwergegevens. |

### Bewijs en afbakening

De volgende aanroepen gaven lokaal HTTP 403 bij `tools/serve_web_connected.py`.
De Pages-functie in `functions/api/[[path]].js` gaf voor dezelfde methode en hetzelfde
pad `false` via `isAllowedApiRoute`. Deze controles gebruikten een lokale testserver
met een gesimuleerde upstream. De gateway kreeg de geblokkeerde aanvragen niet.

| Methode | Pad zonder query | Aanroeper |
| --- | --- | --- |
| POST | `/auth/name-change` | `AuthService.complete_required_name_change` |
| GET | `/auth/name-change/options` | `AuthService.load_name_restore_options` |
| POST | `/auth/name-change/restore` | `AuthService.restore_previous_trainer_name` |
| GET | `/battle/celadon/exhibition/spectate` | `UIOverlay.start_celadon_exhibition_spectate` met `roundId` |

De handlers staan in `account-service/routes.py` en
`gateway/routes/godot_battle_orchestrator.py`. Voeg bij een reparatie per methode en
pad een positieve test toe en behoud de bestaande controles op sessie en rechten.
Voor `/pokemon/parse`, `/team/parse` en `/pokemon/create` vonden we uitsluitend
clientmethoden zonder actieve aanroep. Die tellen niet mee als ontbrekende spelfuncties.

Voor Thieving draaide in Chromium tijdelijk een testscene in het geheugen van de
WebAssembly-export. Met een gesimuleerde bestemming in Viridian City riep die
`ThievingService.complete_deferred_arrest` aan voor `ViridianJail` en de helper
`_teleport_to_destination` voor `FromPokecenter`. De testscene gaf beide
kaartwissels door aan de echte `World.load_map`. Beide keren volgde de fout
`World.load_map is disabled in the browser demo`. De test simuleerde geen volledige
straftijd of latere hersynchronisatie. De gewone uitgang naar Pallet Town werkt in
de accounttest via een door de server goedgekeurde overgang.

## Wat is getest

De huidige client gebruikt voor spelacties gedeelde `/game/*`-routes. Een aantal
oudere tests gebruikt nog `/auth/web/*`. De beperkingen van die oudere routes
gelden niet automatisch voor de huidige interface. De [check van september](browser-release-readiness.md)
beschrijft de situatie van toen.

| Onderdeel | Wat lokaal is aangetoond | Wat openblijft |
| --- | --- | --- |
| Wereld en gevechten | Chromium doorliep registratie, login, wereldstart, een huisuitgang, teamselectie en een beurt AI Sparring met Gen5-sprites. De accountservice gebruikte SQLite en de tegenstander gaf vooraf bepaalde antwoorden. | Een volledig gevecht tegen de live simulator, een ranked wedstrijd en herstel bij verbindingsverlies. |
| Quests en NPC’s | De nieuwe accounttest doorloopt het gesprek met de vader en de starterkeuze via de gedeelde routes. Het desktopprofiel bevat dezelfde voortgang en hetzelfde team. Chromium ontving NPC-gegevens. Ook Oak’s Parcel en Town Map slagen via oudere routes. | Latere verhaallijnen per NPC doorspelen. Een laadbare kaart garandeert geen werkende quest. |
| Mounts en uiterlijk | Godot controleerde landmounts, Surf, laagvolgorde en de interface voor varianten. De accountservice testte licenties, uitrusting en varianten. Chromium publiceerde de gekozen kleding bij de positie. | Elke combinatie in beweging en de oudere suite voor het vrijspelen van kleding. |
| Multiplayer | Een gatewaytest wisselde posities uit tussen één desktopidentiteit en twee browseridentiteiten. Gerichte tests dekten chat, coöp, gevechtssockets en zichtbaarheid in Guild Bases. | Live samenspelen met meerdere apparaten. Coöp stond uit bij de Chromium-test en antwoordde daar met 503. |
| Overdracht en guilds | Browsertokens werkten in de tests voor ruilen, uitlenen, Aether Exchange, Guild Bank en mailbijlagen. De tests controleren ook eigendom, rechten en herhaalde aanvragen. | Gelijktijdige bediening door twee spelers via de volledige interface. |
| Events en Aether Clash | De servertests dekten boosts, wekelijkse bazen, Clash-uitdagingen, guildrechten en teruggave van inzet. Godot controleerde de lobby. Het browseraccount zonder guild kreeg zoals verwacht 403 bij het ophalen van uitdagingen. | Een volledige Clash met twee guilds en uitbetaling na een live evenement. |

## Bewuste verschillen en onzekerheden

- In de browser zijn gevechten 2D. De desktopkeuze voor 2.5D en 3D ontbreekt bewust.
  De browser haalt extra kaarten en sprites op aanvraag op en gebruikt browseraudio.
- Websessies zijn gescheiden van desktopsessies. De keuze om ingelogd te blijven
  bepaalt of de browser de sessie per tabblad of blijvend bewaart.
- `tools/build_web_preview.py` schrijft `ranked: false` in het buildrapport.
  De client toont de PvP-keuze en de beschikbaarheidsroute voor ranked antwoordde
  in de test met 200. Die status zegt niets over het daadwerkelijk starten van een
  wedstrijd. Controleer dit voordat het buildrapport wordt aangepast.
- De eerste Chromium-run gaf een waarschuwing over een time-out bij verhaalgegevens.
  De tweede run gaf geen waarschuwingen. De oorzaak is niet vastgesteld. De lokale
  testserver bevat nu ook de ontbrekende Encounter Guard-route en de browsertest
  wacht op een succesvolle aanvraag.
- `tests.test_appearance_unlocks` kan niet starten door de verwijderde helper
  `_delete_resettable_inventory_items`. De acht gerichte kledingtests slagen.
  Eén gatewaytest voor de optionele simulator is overgeslagen.

## Controles herhalen

Gebruik een toegewezen slot met een verse webexport en de kaartmodules.

- Voer `node tests/web_cloudflare_function_test.mjs` en
  `python -m unittest discover -s tests -p test_web_connected_proxy.py` uit in de frontend.
  De bijgewerkte routelijst telt 198 toegestane en 42 geweigerde combinaties.
  De lokale tests openen de zes WebSockets via de testclient.
  De negatieve controles omvatten verkeerde methoden en afwijkende paden.
- Draai `tests/web_accounts_browser_smoke.cjs` tegen de lokale preview met Playwright
  en `POKEAETHER_TEST_PYTHON` ingesteld op de backendwrapper `ops/web_browser_test_python`.
  Gebruik het runtimeslot. De test gebruikt een privépijp naar de testserver.
  Met `POKEAETHER_REQUIRED_NAME_CHANGE=1` moet het testaccount eerst een nieuwe
  naam kiezen. Met `POKEAETHER_THIEVING_ONLY=1` test Chromium na de huisuitgang
  de arrestatie en vrijlating in plaats van AI Sparring. De test simuleert beide
  Thieving-antwoorden en het verstrijken van de straftijd en controleert de
  coördinaten die de browser voor beide aankomsten publiceert.
- Draai in de accountservice onder meer `tests.test_web_sessions`,
  `tests.test_web_asset_transfers` en `tests.test_coop_gameplay_routes`.
  Gebruik in de gateway onder meer `tests.test_web_crossplay` en `tests.test_guild_base_presence`.
  Voer Godot-controles zoals `tests/web_gameplay_readiness_check.gd` en
  `tests/world_presence_roster_check.gd` uit via `slot-env`.

Dit onderzoek omvat geen productiecontrole of releasecertificering.
