import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest

APP = 'omarchy-mouse-lab'
SCRIPT = Path('bin') / (APP + '-setup')
STANDARD = 'require("default.hypr.omarchy")\nrequire("hypr.bindings")\n-- unchanged\n'


class SetupTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.config = self.home / '.config'
        self.main = self.config / 'hypr/hyprland.lua'
        self.bindings = self.main.with_name('bindings.lua')
        self.main.parent.mkdir(parents=True)
        self.main.write_text(STANDARD)
        self.bindings.write_text('-- user keys\n')
        self.env = dict(os.environ, HOME=tmp.name, PATH=tmp.name + ':' + os.environ['PATH'])
        for name, command in {
            'hyprctl': 'case "$1" in repl) echo "${ANSWER:-oml-ok}";; reload) echo ok;; esac',
            'omarchy-shell': 'exit 0'
        }.items():
            path = self.home / name
            path.write_text('#!/bin/sh\n' + command + '\n')
            path.chmod(0o755)

    def setup(self, action='install', success=True):
        proc = subprocess.run([SCRIPT, action], env=self.env, capture_output=True, text=True)
        self.assertEqual(proc.returncode == 0, success, proc.stderr)

    def test_idempotent_roundtrip(self):
        self.setup()
        self.setup()
        self.assertEqual(self.main.read_text().count('finish_oml()'), 1)
        data = self.config / APP / 'lab.json'
        self.assertEqual(json.loads(data.read_text())['devices'], {})
        self.assertEqual(data.stat().st_mode & 0o777, 0o600)
        self.main.write_text(self.main.read_text() + '-- later edit\n')
        self.setup('remove')
        self.assertEqual(self.main.read_text(), STANDARD + '-- later edit\n')
        self.assertTrue(data.exists())
        self.assertFalse(self.main.with_name('oml.lua').exists())

    def test_custom_layout(self):
        self.main.write_text('-- custom')
        self.setup(success=False)
        self.assertEqual(self.main.read_text(), '-- custom')
        self.assertFalse((self.config / APP / 'lab.json').exists())

    def test_rollback(self):
        self.env['ANSWER'] = 'failed'
        self.setup(success=False)
        self.assertEqual(self.main.read_text(), STANDARD)
        self.assertFalse(self.main.with_name('oml.lua').exists())
        self.assertFalse((self.config / APP / 'lab.json').exists())

    def test_legacy(self):
        before = 'local finish_mouse_hub = require("hypr.mouse-hub-capture").install()\n' + STANDARD
        self.main.write_text(before)
        self.bindings.write_text('local m = require("hypr.mouse-hub")\n')
        self.setup()
        self.assertIn('require("hypr.oml")', self.bindings.read_text())
        self.assertTrue((self.config / APP / 'legacy-keys').exists())
        self.setup('remove')
        self.assertEqual(self.main.read_text(), before)
        self.assertIn('require("hypr.mouse-hub")', self.bindings.read_text())

    def test_single_instance_and_restart(self):
        self.env.update(QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
                        XDG_RUNTIME_DIR=str(self.home))
        command = [Path('build') / APP, 'open']
        for _ in range(2):
            first = subprocess.Popen(command, env=self.env, stderr=subprocess.DEVNULL)
            try:
                time.sleep(0.7)
                self.assertIsNone(first.poll())
                second = subprocess.run(command, env=self.env, capture_output=True, timeout=5)
                self.assertEqual(second.returncode, 0, second.stderr)
                self.assertIsNone(first.poll())
            finally:
                first.terminate()
                first.wait(timeout=5)

    def test_invalid_profiles_preserved(self):
        broken = self.config / APP / 'lab.json'
        broken.parent.mkdir()
        broken.write_text('{broken')
        self.setup(success=False)
        self.assertEqual(broken.read_text(), '{broken')
        self.assertEqual(self.main.read_text(), STANDARD)


if __name__ == '__main__':
    unittest.main()
