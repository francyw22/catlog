"""Regression tests for the extended API surface (francyw22/ROBLOX source).

The 2016 ROBLOX repo's Reflection descriptors feed catlog's apidump.json
via scripts/extend_apisurface.py: new classes (NumberValue-era aliases,
DialogRoot, RenderHooksService...), new members on existing classes
(HttpService extra functions), and 2016-era service names accepted by
game:GetService. These tests pin the doors that coverage opened.

Run: python3 -m unittest tests.test_api_surface -v
"""
import asyncio
import unittest
from pathlib import Path

from bot import runner

HAS_ENGINE = runner.ENGINE.is_file() and runner._lune_bin().is_file()
DUMP = Path(__file__).resolve().parents[1] / 'catlog' / 'core' / 'io' / 'apidump.json'

# 2016-era service names the engine must accept via GetService
SERVICES_2016 = [
    'ChatService', 'CoreGuiService', 'DebrisService', 'EngineService',
    'LegacyHopperService', 'PersonalServerService', 'PlatformService',
    'RenderHooksService', 'StarterGuiService', 'StarterPackService',
    'StarterPlayerService', 'StatsService',
]

NEW_CLASSES = ['NumberValue', 'DialogRoot', 'DecalTexture', 'MegaClusterInstance']


@unittest.skipUnless(HAS_ENGINE, 'engine + lune required')
class ExtendedSurfaceTests(unittest.TestCase):
    def _dump(self, payload: bytes) -> bytes:
        res = asyncio.run(runner.run_job(payload, timeout=90, name='attack.lua'))
        return res.output or b''

    def test_extended_dump_is_valid_and_bigger(self):
        import json
        data = json.loads(DUMP.read_text())
        names = {c['Name'] for c in data['Classes']}
        self.assertGreater(len(names), 890, 'extended classes missing')
        for cls in NEW_CLASSES:
            self.assertIn(cls, names, f'{cls} not in dump')

    def test_2016_services_resolve_via_getservice(self):
        lines = [f'local s{i} = game:GetService("{s}")' for i, s in enumerate(SERVICES_2016)]
        payload = ('\n'.join(lines) + '\nprint("ok")\n').encode()
        dump = self._dump(payload)
        for s in SERVICES_2016:
            self.assertIn(f'game:GetService("{s}")'.encode(), dump, f'{s} not traced')
        self.assertNotIn(b'is not a valid Service name', dump)

    def test_numbervalue_has_value_property(self):
        dump = self._dump(
            b'local n = Instance.new("NumberValue")\n'
            b'n.Value = 3.14\n'
            b'print(n.ClassName, n.Value)\n')
        self.assertIn(b'Instance.new("NumberValue")', dump)
        self.assertIn(b'.Value = 3.14', dump)
        self.assertNotIn(b'not a valid member', dump)

    def test_httpservice_surface_extended(self):
        dump = self._dump(
            b'local http = game:GetService("HttpService")\n'
            b'local g = http:GenerateGUID(false)\nprint(g)\n')
        self.assertIn(b':GenerateGUID(false)', dump)
        self.assertNotIn(b'is not a valid member', dump)

    def test_extended_dump_keeps_existing_surface(self):
        """Classes that existed before the extension must be untouched."""
        dump = self._dump(
            b'local p = Instance.new("Part")\n'
            b'p.Anchored = true\n'
            b'print(p.ClassName, p.Anchored)\n')
        self.assertIn(b'.Anchored = true', dump)
        self.assertNotIn(b'is not a valid member', dump)
