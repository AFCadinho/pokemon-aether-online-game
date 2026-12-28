import importlib.util
import json
from pathlib import Path
import tempfile
import threading
import unittest

import httpx
from fastapi.testclient import TestClient
from starlette.websockets import WebSocketDisconnect
from websockets.sync.server import serve

spec = importlib.util.spec_from_file_location("preview_proxy", Path(__file__).resolve().parents[1] / "tools/serve_web_connected.py")
proxy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(proxy)


class ConnectedProxyTests(unittest.TestCase):
    def test_login_media_and_home_icons_are_served_on_demand(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "home-icons").mkdir()
            (root / "login-media").mkdir()
            (root / "mobile-assets").mkdir()
            (root / "mobile-assets/catalog.json").write_text('{}')
            (root / "battle-media").mkdir()
            (root / "battle-media/ss_anne.ogv").write_bytes(b'animation')
            (root / "battle-media/private.file.ogv").write_bytes(b'private')
            (root / "home-icons/catalog.json").write_text('{"normal":{"pikachu":"home-icons/icon.png"},"shiny":{}}')
            (root / "home-icons/icon.png").write_bytes(b"icon")
            (root / "login-media/world.mp4").write_bytes(b"0123456789")
            (root / "login-media/poster.webp").write_bytes(b"poster")
            (root / "web-release-config.json").write_text('{"buildId":"test"}')
            (root / "login-media/private.mp4").write_bytes(b"private")
            (root / "home-icons/private.json").write_text('{}')
            client = TestClient(proxy.create_app("http://127.0.0.1:8000", build=root), base_url="http://localhost")
            catalog = client.get("/home-icons/catalog.json")
            self.assertEqual(catalog.status_code, 200)
            icon = client.get("/" + catalog.json()["normal"]["pikachu"])
            self.assertEqual(icon.content, b"icon")
            self.assertEqual(icon.headers["content-type"], "image/png")
            self.assertEqual(client.get("/mobile-assets/catalog.json").json(), {})
            battle = client.get("/battle-media/ss_anne.ogv")
            self.assertEqual(battle.content, b'animation')
            self.assertEqual(battle.headers["content-type"], "video/ogg")
            self.assertEqual(client.get("/battle-media/private.file.ogv").status_code, 404)
            video = client.get("/login-media/world.mp4")
            self.assertEqual(video.status_code, 200)
            self.assertEqual(video.headers["content-type"], "video/mp4")
            partial = client.get("/login-media/world.mp4", headers={"range": "bytes=2-5"})
            self.assertEqual(partial.status_code, 206)
            self.assertEqual(partial.content, b"2345")
            self.assertEqual(partial.headers["content-range"], "bytes 2-5/10")
            head = client.head("/login-media/world.mp4")
            self.assertEqual(head.status_code, 200)
            self.assertEqual(head.content, b"")
            self.assertEqual(client.get("/login-media/poster.webp").status_code, 200)
            self.assertEqual(client.get("/web-release-config.json").json()["buildId"], "test")
            self.assertEqual(client.get("/login-media/private.mp4").status_code, 404)
            self.assertEqual(client.get("/home-icons/private.json").status_code, 404)

    def test_team_export_accepts_full_party_payload(self):
        calls = []
        def upstream(request):
            calls.append(request)
            return httpx.Response(200, json={"success": True})
        client = TestClient(
            proxy.create_app("http://127.0.0.1:8000", transport=httpx.MockTransport(upstream)),
            base_url="http://localhost",
        )
        self.assertEqual(client.post("/api/team/export", content="x" * 20000).status_code, 200)
        self.assertEqual(len(calls[0].content), 20000)
        self.assertEqual(client.post("/api/team/export", content="x" * (128 * 1024 + 1)).status_code, 413)
        self.assertEqual(len(calls), 1)

    def test_ranked_match_start_reaches_shared_battle_endpoint(self):
        calls = []
        def upstream(request):
            calls.append(request)
            return httpx.Response(200, json={"success": True, "battleId": "battle-test"})
        with tempfile.TemporaryDirectory() as directory:
            client = TestClient(
                proxy.create_app("http://127.0.0.1:8000", Path(directory), transport=httpx.MockTransport(upstream)),
                base_url="http://127.0.0.1:8061",
            )
            path = "/api/battle/pvp/matches/test-match/start-battle"
            response = client.post(path, json={}, headers={"authorization": "Bearer test-only"})
            self.assertEqual(response.status_code, 200)
            self.assertEqual(calls[0].url.path, path.removeprefix("/api"))
            self.assertEqual(calls[0].headers["authorization"], "Bearer test-only")
            self.assertEqual(calls[0].headers["x-pokeaether-client-platform"], "web")
            self.assertEqual(client.get("/api/battle/pvp/matches/test-match/spectate").status_code, 200)
            self.assertEqual(client.get(path).status_code, 403)
            self.assertEqual(client.post("/api/battle/pvp/matches/test-match/settle").status_code, 403)

    def test_adventure_party_uses_shared_browser_and_desktop_client_paths(self):
        root = Path(__file__).resolve().parents[1]
        service = (root / "scripts/services/coop_service.gd").read_text()
        world = (root / "scripts/world/world.gd").read_text()
        overlay = (root / "scripts/ui/ui_overlay_base.gd").read_text()
        interactions = (root / "scripts/ui/player_interaction_coordinator.gd").read_text()
        battle = (root / "scripts/battle/battle.gd").read_text()
        self.assertNotIn('or OS.has_feature("web")', service)
        self.assertIn('socials_adventure_party_button.visible = true', overlay)
        self.assertIn('if coop_service != null and bool(coop_service.get("available")) and _service_dictionary(coop_service.get("activity")).is_empty():\n\t\t_add_context_action("Invite to Adventure Party"', interactions)
        self.assertIn('player.process_mode = web_player_process_mode_before_load\n\t\t\t_setup_coop_controls()', world)
        self.assertNotIn('if coop_world_ready or OS.has_feature("web"):', world)
        self.assertIn('func _prefetch_coop_web_battle_sprites(', world)
        self.assertIn('player_sprite_box.web_sprite_upgrades_allowed = OS.has_feature("web")', battle)

    def test_module_manifest_is_available_without_opening_other_json(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "modules").mkdir()
            (root / "modules/manifest.json").write_text('{"schemaVersion":1,"modules":{}}')
            (root / "modules/private.json").write_text('{}')
            (root / "private.json").write_text('{}')
            client = TestClient(proxy.create_app("http://127.0.0.1:8000", build=root), base_url="http://localhost")
            result = client.get("/modules/manifest.json")
            self.assertEqual(result.status_code, 200)
            self.assertEqual(result.json()["schemaVersion"], 1)
            self.assertEqual(result.headers["content-type"], "application/json")
            self.assertEqual(client.get("/modules/private.json").status_code, 404)
            self.assertEqual(client.get("/private.json").status_code, 404)

    def test_upstream_websocket_keepalive_tolerates_local_development_stalls(self):
        self.assertEqual(proxy.UPSTREAM_WEBSOCKET_OPTIONS["ping_interval"], 30)
        self.assertEqual(proxy.UPSTREAM_WEBSOCKET_OPTIONS["ping_timeout"], 120)
        self.assertEqual(proxy.UPSTREAM_WEBSOCKET_OPTIONS["close_timeout"], 5)
        self.assertEqual(proxy.UPSTREAM_WEBSOCKET_OPTIONS["max_size"], 65536)

    def test_local_target_validation(self):
        for url in ["https://pokeaether.com", "http://localhost:8000", "http://127.0.0.1:8000/path", "http://user:pass@127.0.0.1:8000", "http://127.0.0.1:8000?target=remote"]:
            with self.assertRaises(ValueError):
                proxy.create_app(url)

    def test_http_boundary_headers_payload_and_static_security(self):
        calls = []
        def upstream(request):
            calls.append(request)
            return httpx.Response(200, json={"ok": True})
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "index.html").write_text("test export")
            (root / "world-preview.webp").write_bytes(b"test-webp")
            (root / ".secret").write_text("not served")
            (root / "external.js").symlink_to("/etc/passwd")
            client = TestClient(proxy.create_app("http://127.0.0.1:8000", root, transport=httpx.MockTransport(upstream)), base_url="http://127.0.0.1:8061")
            result = client.post("/api/auth/web/login", json={"username": "test"}, headers={
                "authorization": "Bearer test-only", "x-pokeaether-client-platform": "windows", "x-pokeaether-client-build": "web-test",
                "cf-connecting-ip": "203.0.113.12", "x-forwarded-for": "203.0.113.13",
            })
            self.assertEqual(result.status_code, 200)
            self.assertEqual(calls[0].url.path, "/auth/web/login")
            self.assertEqual(calls[0].headers["x-pokeaether-client-platform"], "web")
            self.assertEqual(calls[0].headers["authorization"], "Bearer test-only")
            self.assertNotIn("cf-connecting-ip", calls[0].headers)
            self.assertNotIn("x-forwarded-for", calls[0].headers)
            self.assertEqual(json.loads(calls[0].content), {"username": "test"})
            self.assertEqual(client.get("/api/auth/web/world").status_code, 200)
            self.assertEqual(client.put("/api/auth/web/world", json={"mapId": "kanto_pallet_town"}).status_code, 200)
            self.assertEqual(client.get("/api/auth/web/preferences").status_code, 200)
            self.assertEqual(client.put("/api/auth/web/preferences", json={"runningShoes": True}).status_code, 200)
            self.assertEqual(client.get("/api/auth/web/hotbar").status_code, 200)
            self.assertEqual(client.put("/api/auth/web/hotbar", json={"slots": []}).status_code, 200)
            self.assertEqual(client.get("/api/auth/web/player-actions").status_code, 200)
            self.assertEqual(client.post("/api/auth/web/player-actions/escape-rope/execute", json={"requestId": "test", "parameters": {}}).status_code, 200)
            self.assertEqual(client.get("/api/auth/web/world/transitions/kanto_pallet_town__to_route_1/access").status_code, 200)
            self.assertEqual(client.post("/api/auth/web/world/transitions/kanto_pallet_town__to_route_1/enter", json={"facingDirection": "down"}).status_code, 200)
            self.assertEqual(client.get("/api/auth/web/world/areas/kanto_players_house/access").status_code, 200)
            self.assertEqual(client.get("/api/auth/web/world/story").status_code, 200)
            self.assertEqual(client.post("/api/auth/web/world/story/bootstrap").status_code, 200)
            self.assertEqual(client.post("/api/auth/web/npc-rewards/test-reward/claim").status_code, 200)
            self.assertEqual(client.post("/api/auth/web/npc-quest-item-turn-ins/test-turn-in/claim").status_code, 200)
            self.assertEqual(client.get("/api/auth/web/profile").status_code, 200)
            self.assertEqual(client.get("/api/auth/web/party").status_code, 200)
            self.assertEqual(client.get("/api/auth/web/starter/options").status_code, 200)
            self.assertEqual(client.post("/api/auth/web/starter", json={"speciesId": "bulbasaur"}).status_code, 200)
            self.assertEqual(client.get("/api/auth/web/ai-sparring/statistics").status_code, 200)
            self.assertEqual(client.get("/api/auth/web/ai-sparring/history?limit=20&offset=0").status_code, 200)
            self.assertEqual(client.delete("/api/auth/web/ai-sparring/history").status_code, 200)
            self.assertEqual(client.get("/api/battle/pvp/training/ai/teams").status_code, 200)
            self.assertEqual(client.get("/api/battle/pvp/training/ai/live").status_code, 200)
            stats_response = client.get("/api/pokemon/stats?species=rattata&level=2")
            self.assertEqual(stats_response.status_code, 200)
            self.assertEqual(dict(calls[-1].url.params), {"species": "rattata", "level": "2"})
            pokedex_response = client.get(
                "/api/auth/web/pokedex/species?limit=50&offset=0&dex=national&shiny=false"
            )
            self.assertEqual(pokedex_response.status_code, 200)
            self.assertEqual(calls[-1].url.path, "/auth/web/pokedex/species")
            self.assertEqual(calls[-1].url.params["limit"], "50")
            item_dex_response = client.get(
                "/api/auth/web/items/search?q=ball&limit=50&offset=0"
            )
            self.assertEqual(item_dex_response.status_code, 200)
            self.assertEqual(calls[-1].url.path, "/auth/web/items/search")
            self.assertEqual(calls[-1].url.params["q"], "ball")
            self.assertEqual(client.get("/api/battle/pvp/training/ai/live/training-test/spectate").status_code, 200)
            sprite = client.get("/pokemon-assets/battle/front/pikachu/animation.json")
            self.assertEqual(sprite.status_code, 200)
            self.assertEqual(sprite.headers["cache-control"], "no-cache")
            self.assertEqual(client.get("/pokemon-assets/battle/front/pikachu/other.txt").status_code, 404)
            self.assertEqual(client.get("/api/battle/pvp/training/ai/teams/catalog-team").status_code, 200)
            self.assertEqual(client.post("/api/battle/pvp/training/ai/battles", json={}).status_code, 200)
            # A complete six-Pokémon party can exceed the generic UI request
            # limit. PvE battle creation keeps a bounded, larger allowance.
            self.assertEqual(client.post("/api/battle/wild-encounter", content="x" * 20000).status_code, 200)
            self.assertEqual(client.post("/api/battle/trainer", content="x" * 20000).status_code, 200)
            for action in ("state", "invite", "accept", "close-invitation", "leave", "start", "cancel",
                           "grass-step", "decision", "acknowledge", "capture"):
                self.assertEqual(client.post("/api/game/coop/" + action, json={}).status_code, 200)
            self.assertEqual(client.get("/api/game/coop/state").status_code, 200)
            self.assertEqual(client.post("/api/game/coop/internal").status_code, 403)
            self.assertEqual(client.post("/api/battle/training-test/choice-and-resolve", json={}).status_code, 200)
            self.assertEqual(client.get("/api/battle/training-test/state").status_code, 200)
            self.assertEqual(client.get("/api/npcs/kanto_players_house_father").status_code, 200)
            self.assertEqual(client.get("/api/trainers/kanto_route_1_lass_zoe").status_code, 200)
            self.assertEqual(client.get("/api/overworld-pokemon/kanto_route_1_sentret_1").status_code, 200)
            self.assertEqual(client.put("/api/auth/web/world/activity", json={"activityState": "battle"}).status_code, 200)
            self.assertEqual(client.get("/api/dialogues/kanto_players_house_father_starter_intro").status_code, 200)
            self.assertEqual(client.post("/api/npcs/kanto_players_house_father").status_code, 403)
            for path in ["/api/auth/login", "/api/internal/test", "/api/pvp/queues/ranked/join"]:
                self.assertEqual(client.post(path).status_code, 403)
            self.assertEqual(client.post("/api/auth/web/login", content="x" * 16385).status_code, 413)
            self.assertEqual(client.post("/api/battle/wild-encounter", content="x" * (128 * 1024 + 1)).status_code, 413)
            self.assertEqual(client.get("/", headers={"host": "attacker.example"}).status_code, 403)
            self.assertEqual(client.get("/", headers={"origin": "https://attacker.example"}).status_code, 403)
            static = client.get("/")
            self.assertEqual(static.text, "test export")
            self.assertEqual(static.headers["cross-origin-opener-policy"], "same-origin")
            self.assertEqual(static.headers["cross-origin-embedder-policy"], "require-corp")
            self.assertIn("frame-ancestors 'none'", static.headers["content-security-policy"])
            world_preview = client.get("/world-preview.webp")
            self.assertEqual(world_preview.status_code, 200)
            self.assertEqual(world_preview.headers["content-type"], "image/webp")
            self.assertEqual(world_preview.content, b"test-webp")
            for path in ["/.secret", "/external.js", "/%2e%2e/etc/passwd"]:
                self.assertEqual(client.get(path).status_code, 404)
            self.assertEqual(len(calls), 52)

    def test_redirects_and_upstream_failure_are_not_followed_or_exposed(self):
        for handler, status in [(lambda _: httpx.Response(302, headers={"Location": "https://example.com"}), 502),
                                (lambda _: (_ for _ in ()).throw(httpx.ConnectError("private detail")), 503)]:
            client = TestClient(proxy.create_app("http://127.0.0.1:8000", transport=httpx.MockTransport(handler)), base_url="http://localhost")
            result = client.get("/api/auth/web/meta")
            self.assertEqual(result.status_code, status)
            self.assertNotIn("private detail", result.text)

    def test_browser_release_gameplay_and_restriction_matrix(self):
        import json
        routes = json.loads((proxy.ROOT / "tests/fixtures/web_release_routes.json").read_text())
        calls = []
        def handler(request):
            calls.append(request)
            return httpx.Response(200, json={"ok": True})
        client = TestClient(proxy.create_app("http://127.0.0.1:8000", transport=httpx.MockTransport(handler)), base_url="http://localhost")
        for method, path in routes["allowed"]:
            if path.startswith("/ws/"):
                continue  # WebSocket routes are exercised with an actual upgrade below.
            self.assertEqual(client.request(method, "/api" + path).status_code, 200, (method, path))
        exhibition = "/battle/celadon/exhibition/spectate?roundId=67b98a12-93a4-4a2d-b1ab-f1f49fa2887f"
        spectator = client.get("/api" + exhibition, headers={"authorization": "Bearer test-only"})
        self.assertEqual(spectator.status_code, 200)
        self.assertEqual(calls[-1].url.raw_path.decode(), exhibition)
        self.assertEqual(calls[-1].headers["authorization"], "Bearer test-only")
        accepted = len(calls)
        for method, path in routes["denied"]:
            self.assertEqual(client.request(method, "/api" + path).status_code, 403, (method, path))
        self.assertEqual(len(calls), accepted, "disabled operations must never reach upstream")

    def test_websocket_roundtrip_and_close_through_same_origin_path(self):
        paths = []
        def echo(socket):
            paths.append(socket.request.path)
            socket.send(socket.recv())
            socket.close(1000)
        with serve(echo, "127.0.0.1", 0) as upstream:
            worker = threading.Thread(target=upstream.serve_forever, daemon=True)
            worker.start()
            port = upstream.socket.getsockname()[1]
            client = TestClient(proxy.create_app(f"http://127.0.0.1:{port}"), base_url="http://localhost")
            with client.websocket_connect("ws://localhost/api/ws/chat?token=test-only&clientBuild=web-test&clientPlatform=windows") as socket:
                socket.send_text("ping")
                self.assertEqual(socket.receive_text(), "ping")
                self.assertEqual(socket.receive()["code"], 1000)
            self.assertIn("clientPlatform=web", paths[0])
            with client.websocket_connect("ws://localhost/api/ws/world-presence?token=test-only&clientBuild=web-test") as socket:
                socket.send_text("presence")
                self.assertEqual(socket.receive_text(), "presence")
                self.assertEqual(socket.receive()["code"], 1000)
            self.assertIn("/ws/world-presence", paths[1])
            with client.websocket_connect(
                "ws://localhost/api/ws/pve-live?token=test-only&clientBuild=web-test"
            ) as socket:
                socket.send_text("spectate")
                self.assertEqual(socket.receive_text(), "spectate")
                self.assertEqual(socket.receive()["code"], 1000)
            self.assertIn("/ws/pve-live", paths[2])
            with client.websocket_connect(
                "ws://localhost/api/ws/training-live?token=test-only&clientBuild=web-test"
            ) as socket:
                socket.send_text("training-spectate")
                self.assertEqual(socket.receive_text(), "training-spectate")
                self.assertEqual(socket.receive()["code"], 1000)
            self.assertIn("/ws/training-live", paths[3])
            with client.websocket_connect(
                "ws://localhost/api/ws/trade?token=test-only&clientBuild=web-test&clientPlatform=windows"
            ) as socket:
                socket.send_text('{"v":1,"type":"trade.join","tradeId":"test-trade","lastEventSeq":0}')
                self.assertIn('"trade.join"', socket.receive_text())
                self.assertEqual(socket.receive()["code"], 1000)
            self.assertTrue(paths[4].startswith("/ws/trade?"))
            self.assertIn("clientPlatform=web", paths[4])
            with client.websocket_connect(
                "ws://localhost/api/ws/pvp-battle?token=test-only&clientBuild=web-test"
            ) as socket:
                socket.send_text("battle")
                self.assertEqual(socket.receive_text(), "battle")
                self.assertEqual(socket.receive()["code"], 1000)
            self.assertTrue(paths[5].startswith("/ws/pvp-battle?"))
            upstream.shutdown()
            worker.join(timeout=5)

    def test_websocket_preserves_policy_rejection_and_blocks_other_origins(self):
        def reject(socket):
            socket.close(1008)
        with serve(reject, "127.0.0.1", 0) as upstream:
            worker = threading.Thread(target=upstream.serve_forever, daemon=True)
            worker.start()
            port = upstream.socket.getsockname()[1]
            client = TestClient(proxy.create_app(f"http://127.0.0.1:{port}"))
            with client.websocket_connect("ws://localhost/api/ws/chat?token=test-only") as socket:
                self.assertEqual(socket.receive()["code"], 1008)
            for channel in ("chat", "trade"):
                with self.assertRaises(WebSocketDisconnect) as rejected:
                    with client.websocket_connect(f"ws://localhost/api/ws/{channel}", headers={"origin": "https://attacker.example"}):
                        self.fail("foreign origin was accepted")
                self.assertEqual(rejected.exception.code, 1008)
                with self.assertRaises(WebSocketDisconnect) as rejected:
                    with client.websocket_connect(f"ws://localhost/api/ws/{channel}?token=test-only&untrusted=1"):
                        self.fail("untrusted WebSocket query was accepted")
                self.assertEqual(rejected.exception.code, 1008)
            upstream.shutdown()
            worker.join(timeout=5)


if __name__ == "__main__":
    unittest.main()
