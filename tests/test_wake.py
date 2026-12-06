import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = shutil.which('qmltestrunner') or '/usr/lib/qt6/bin/qmltestrunner'


class WakeTests(unittest.TestCase):
    @unittest.skipUnless(Path(RUNNER).exists(), 'Qt test runner unavailable')
    def test_actual_wake_functions(self):
        source = (ROOT / 'Service.qml').read_text()
        functions = '\n'.join(re.search(r'  function '+name+r'\([^\n]*\) \{.*?\n  \}', source, re.S).group(0) for name in ['startBlankWindow','rearmAfterBlank','runWake','handleLockedActivity'])
        self.assertIn('if (!isIdle) root.handleLockedActivity()', source)
        qml = '''import QtQuick
import QtTest
Item {
 id: root
 property bool lockRequested: true
 property bool displayBlanked: true
 property int blankDelaySeconds: 120
 property int starts: 0
 function logEvent(event) {}
 QtObject { id: wakeProcess; property bool running: false }
 QtObject { id: idleBlankTimer; property double armedAt: 0; function stop() {} function start() {root.starts++} }
 @FUNCTIONS@
 TestCase {
  name: "LockedActivityWake"
  function init() {root.lockRequested=true;root.displayBlanked=true;root.blankDelaySeconds=120;root.starts=0;wakeProcess.running=false}
  function test_blanked_input_sends_wake() {root.handleLockedActivity();verify(wakeProcess.running);verify(!root.displayBlanked);compare(root.starts,1)}
  function test_visible_input_keeps_fixed_countdown() {root.displayBlanked=false;root.handleLockedActivity();verify(!wakeProcess.running);compare(root.starts,0)}
  function test_unlocked_activity_does_nothing() {root.lockRequested=false;root.handleLockedActivity();verify(!wakeProcess.running);compare(root.starts,0)}
  function test_running_wake_does_not_restart_process() {wakeProcess.running=true;root.handleLockedActivity();verify(wakeProcess.running);compare(root.starts,1);root.handleLockedActivity();compare(root.starts,1)}
 }
}
'''.replace('@FUNCTIONS@', functions)
        with tempfile.TemporaryDirectory() as directory:
            (Path(directory) / 'tst_wake.qml').write_text(qml)
            env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QPA_PLATFORMTHEME='', QT_QUICK_CONTROLS_STYLE='Basic')
            result = subprocess.run([RUNNER,'-input',directory,'-o','-,txt'],env=env,text=True,capture_output=True,timeout=30)
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)
            self.assertIn('6 passed, 0 failed',result.stdout)


if __name__ == '__main__':
    unittest.main()
