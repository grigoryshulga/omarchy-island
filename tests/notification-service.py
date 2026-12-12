#!/usr/bin/env python3
"""Exercise the real notification service on a private D-Bus, never the desktop bus."""
from session import ensure
ensure()
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

project = Path(__file__).resolve().parents[1]


def run(root):
    import dbus
    env = dict(os.environ, HOME=str(root / 'home'), QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software')
    log = (root / 'service.log').open('w+')
    process = subprocess.Popen(['qs', '-p', str(root), '--no-color'], env=env, stdout=log, stderr=subprocess.STDOUT)

    def ipc(method, *args):
        return subprocess.check_output(['qs', 'ipc', '-p', str(root), 'call', 'test', method, *map(str, args)], env=env, text=True, stderr=subprocess.DEVNULL).strip()

    def notif_ipc(method, *args):
        return subprocess.check_output(['qs', 'ipc', '-p', str(root), 'call', 'notifications', method, *map(str, args)], env=env, text=True, stderr=subprocess.DEVNULL).strip()

    def state():
        return json.loads(ipc('state'))

    def wait_for(predicate):
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            try:
                value = state()
                if predicate(value):
                    return value
            except (subprocess.CalledProcessError, json.JSONDecodeError):
                pass
            time.sleep(.04)
        raise AssertionError('Notification state did not settle')

    try:
        wait_for(lambda s: s['loaded'])
        bus = dbus.SessionBus()
        api = dbus.Interface(bus.get_object('org.freedesktop.Notifications', '/org/freedesktop/Notifications'), 'org.freedesktop.Notifications')

        def send(title, replace=0, hints=None, actions=None):
            return int(api.Notify('Test sender', dbus.UInt32(replace), '', title, 'Body', dbus.Array(actions or [], signature='s'), dbus.Dictionary(hints or {}, signature='sv'), dbus.Int32(-1)))

        # Focus only suppresses presentation, and leaving T3 never replays it.
        ipc('focusApp', 'foot')
        ipc('t3Activity')
        assert state()['t3Arrivals'] == 1 and state()['latestT3']
        ipc('focusApp', 'com.t3tools.T3Code')
        assert state()['t3Focused'] and state()['latestT3'] is None
        ipc('t3Activity')
        assert state()['t3Arrivals'] == 1
        ipc('focusApp', '')
        assert not state()['t3Focused'] and state()['t3Arrivals'] == 1
        ipc('t3Activity')
        assert state()['t3Arrivals'] == 2
        ipc('focusApp', 'com.t3tools.T3Code.Other')
        ipc('t3Activity')
        assert state()['t3Arrivals'] == 3, 'Unrelated app was suppressed'
        ipc('focusApp', 'com.t3tools.T3Code')

        first = send('Unread')
        s = wait_for(lambda s: len(s['active']) == 1)
        assert s['latest'], 'T3 focus suppressed another notification source'
        key = s['active'][0]['key']
        arrival = s['arrival']
        send('Updated', first)
        s = wait_for(lambda s: len(s['active']) == 1 and s['active'][0]['summary'] == 'Updated')
        assert s['latest']['summary'] == 'Updated' and s['latest']['key'] == key
        assert s['arrival'] == arrival and s['toastCount'] == 1, 'A replacement announced a new event'
        others = [send('Second message'), send('Third message')]
        s = wait_for(lambda s: len(s['active']) == 3)
        assert s['arrival'] == arrival + 2 and s['toastCount'] == 3
        send('Third message edited', others[-1])
        s = wait_for(lambda s: s['latest']['summary'] == 'Third message edited')
        assert s['arrival'] == arrival + 2 and s['toastCount'] == 3
        for identifier in others:
            api.CloseNotification(dbus.UInt32(identifier))
        api.CloseNotification(dbus.UInt32(first))
        wait_for(lambda s: not s['active'] and not s['history'] and not s['latest'])

        second = send('Read after popup timeout')
        key = wait_for(lambda s: len(s['active']) == 1)['active'][0]['key']
        ipc('age', key)
        wait_for(lambda s: not s['active'] and len(s['history']) == 1)
        assert state()['refs'] == 1, 'Timeout lost the sender reference'
        api.CloseNotification(dbus.UInt32(second))
        wait_for(lambda s: not s['active'] and not s['history'] and s['refs'] == 0)

        third = send('Update after timeout')
        key = wait_for(lambda s: len(s['active']) == 1)['active'][0]['key']
        ipc('age', key)
        wait_for(lambda s: len(s['history']) == 1)
        send('Back in active', third)
        wait_for(lambda s: len(s['active']) == 1 and not s['history'])
        ipc('clearActive')
        s = wait_for(lambda s: not s['active'] and len(s['history']) == 1)
        assert s['history'][0]['closed_reason'] == 'dismissed'
        assert s['refs'] == 0
        ipc('saveState')
        saved = json.loads((root / 'home/.local/state/omarchy/island/notifications.json').read_text())
        assert saved['history'][0]['closed_reason'] == 'dismissed', 'Save overwrote the closing reason'
        send('Still unread')
        wait_for(lambda s: len(s['active']) == 1)
        ipc('clearArchive')
        wait_for(lambda s: len(s['active']) == 1 and not s['history'])
        ipc('clearActive')
        ipc('clearArchive')
        wait_for(lambda s: not s['active'] and not s['history'])
        send('Transient', hints={'transient': dbus.Boolean(True)})
        key = wait_for(lambda s: len(s['active']) == 1)['active'][0]['key']
        ipc('age', key)
        wait_for(lambda s: not s['active'] and not s['history'] and s['refs'] == 0)
        # Capacity eviction must retain the new notification and let the sender
        # recall older rows from history; references remain bounded.
        ids = [send('Capacity ' + str(i)) for i in range(102)]
        s = wait_for(lambda s: len(s['active']) == 100 and len(s['history']) == 2)
        assert s['refs'] == 102
        assert any(row['originalId'] == ids[-1] for row in s['active']), 'Newest notification was evicted'
        api.CloseNotification(dbus.UInt32(s['history'][0]['originalId']))
        wait_for(lambda s: len(s['history']) == 1 and s['refs'] == 101)
        ipc('expireHistory')
        wait_for(lambda s: not s['history'] and s['refs'] == 100)
        ipc('clearActive')
        wait_for(lambda s: not s['active'] and len(s['history']) == 100)
        send('Unread at restart')
        wait_for(lambda s: len(s['active']) == 1)
        ipc('saveState')
        process.terminate()
        process.wait(timeout=5)
        process = subprocess.Popen(['qs', '-p', str(root), '--no-color'], env=env, stdout=log, stderr=subprocess.STDOUT)
        s = wait_for(lambda s: s['loaded'] and not s['active'] and len(s['history']) == 100)
        assert s['refs'] == 0, 'Restart restored live sender references'
        assert any(row['closed_reason'] == 'dismissed' for row in s['history'])
        assert any(row['summary'] == 'Unread at restart' and row['closed_reason'] == 'restart' for row in s['history'])
        ipc('clearArchive')
        api = dbus.Interface(bus.get_object('org.freedesktop.Notifications', '/org/freedesktop/Notifications'), 'org.freedesktop.Notifications')
        send('Survive disabling')
        wait_for(lambda s: len(s['active']) == 1)
        for _ in range(2):
            ipc('enableNotifications', 'off')
            wait_for(lambda s: not s['active'] and len(s['history']) == 1)
            ipc('saveState')
            ipc('enableNotifications', 'on')
            s = wait_for(lambda s: len(s['history']) == 1)
            assert s['history'][0]['summary'] == 'Survive disabling'
            ipc('saveState')
        process.terminate()
        process.wait(timeout=5)
        process = subprocess.Popen(['qs', '-p', str(root), '--no-color'], env=env, stdout=log, stderr=subprocess.STDOUT)
        s = wait_for(lambda s: s['loaded'] and len(s['history']) == 1)
        assert s['history'][0]['summary'] == 'Survive disabling', 'Disable/re-enable erased persisted history'
        api = dbus.Interface(bus.get_object('org.freedesktop.Notifications', '/org/freedesktop/Notifications'), 'org.freedesktop.Notifications')
        ipc('clearArchive')
        wait_for(lambda s: not s['history'])

        # Native notification IPC contracts: dismissOne archives, keyboard/showHistory emit signals, invokeAction runs 1-based non-default action.
        assert notif_ipc('keyboard') == 'ok' and state()['keyboardRequests'] == 1
        assert notif_ipc('showHistory') == 'ok' and state()['historyRequests'] == 1
        assert notif_ipc('dismissOne') == 'none'
        assert notif_ipc('invokeAction', 1) == 'none'
        send('Dismiss to history', actions=['default', 'Open', 'reply', 'Reply'])
        s = wait_for(lambda s: len(s['active']) == 1)
        assert notif_ipc('invokeAction', 9) == 'none'
        assert notif_ipc('invokeAction', 1) == 'ok'
        s = wait_for(lambda s: not s['active'] and len(s['history']) == 1)
        assert s['history'][0]['closed_reason'] == 'activated'
        ipc('clearArchive')
        send('Archive via dismissOne')
        wait_for(lambda s: len(s['active']) == 1)
        assert notif_ipc('dismissOne') == 'ok'
        s = wait_for(lambda s: not s['active'] and len(s['history']) == 1)
        assert s['history'][0]['summary'] == 'Archive via dismissOne' and s['history'][0]['closed_reason'] == 'dismissed'
        ipc('clearArchive')

        # Session lock and fullscreen suppression keep entries tracked without announcing toasts.
        arrival_before = state()['arrival']
        ipc('setLocked', 'on')
        send('Locked normal')
        send('Locked critical', hints={'urgency': dbus.Byte(2)})
        s = wait_for(lambda s: len(s['active']) == 2)
        assert s['arrival'] == arrival_before and s['latest'] is None, 'Locked session emitted a toast'
        ipc('setLocked', 'off')
        ipc('clearActive')
        ipc('clearArchive')
        ipc('setFullscreen', 'on')
        send('Fullscreen normal')
        s = wait_for(lambda s: len(s['active']) == 1)
        assert s['arrival'] == arrival_before and s['latest'] is None, 'Fullscreen suppressed failed for non-critical toast'
        send('Fullscreen critical', hints={'urgency': dbus.Byte(2)})
        s = wait_for(lambda s: len(s['active']) == 2 and s['arrival'] == arrival_before + 1)
        assert s['latest'] and s['latest']['summary'] == 'Fullscreen critical'
        ipc('setFullscreen', 'off')
        ipc('clearActive')
        ipc('clearArchive')
        print('PASS: D-Bus replacement, recall before/after timeout, separate clearing, transient rows, capacity, retention and restart history.')
    finally:
        process.terminate()
        process.wait(timeout=5)
        log.seek(0)
        output = log.read()
        log.close()
        if any(error in output for error in ['ReferenceError:', 'TypeError:', 'Cannot assign', 'Unable to assign']):
            raise AssertionError(output)


if len(sys.argv) > 1:
    run(Path(sys.argv[1]))
else:
    with tempfile.TemporaryDirectory(prefix='island-notifications-') as temporary:
        root = Path(temporary)
        (root / 'home').mkdir()
        for name in ['Commons', 'Ui']:
            (root / name).symlink_to(Path('/usr/share/omarchy/shell') / name)
        module = root / 'Island'
        shutil.copytree(project / 'plugin', module)
        (module / 'ReminderState.qml').write_text('import QtQuick\nItem {property bool allowed:false;property var command:[];property var clock:function(){return 0}}\n')
        (module / 'CalendarState.qml').write_text('import QtQuick\nItem {property bool allowed:false;property var helperCommand:[]}\n')
        (module / 'WeatherService.qml').write_text('import QtQuick\nItem {property bool allowed:false;property string unitOverride:"";property string temperatureOverride:"";property int refreshOverride:0}\n')
        (module / 'AgentLimitsState.qml').write_text('import QtQuick\nItem {}\n')
        (module / 'T3State.qml').write_text('import QtQuick\nItem {signal activityChanged(var session)}\n')
        (module / 'IndicatorState.qml').write_text('import QtQuick\nItem {property var consumers:[];property bool downloading:false; function announceMode(mode,on){} function showOsd(payload){return false} function hideOsd(){}}\n')
        (module / 'DictationState.qml').write_text('import QtQuick\nItem {property bool active:false;readonly property bool showing:false}\n')
        (root / 'shell.qml').write_text('''import QtQuick
import Quickshell
import Quickshell.Io
import "Island" as Island
ShellRoot {
  Island.Service {id:service; activeAppId:""}
  property int t3Arrivals:0
  property int keyboardRequests:0
  property int historyRequests:0
  property bool mockFullscreen:false
  Connections {target:service; function onT3Arrival(){t3Arrivals++}}
  Connections {target:service.notifications; function onKeyboardRequested(){keyboardRequests++} function onHistoryRequested(){historyRequests++}}
  Component.onCompleted: service.notifications.isScreenFullscreen = function(screen) { return mockFullscreen }
  IpcHandler {
    target:"test"
    function state():string {return JSON.stringify({loaded:service.loaded,active:service.activeEntries,history:service.historyEntries,refs:Object.keys(service.refs).length,latest:service.latest,arrival:service.arrival,toastCount:service.notifications.toastCount,latestT3:service.latestT3,t3Focused:service.t3Focused,t3Arrivals:t3Arrivals,keyboardRequests:keyboardRequests,historyRequests:historyRequests})}
    function focusApp(appId:string):void {service.activeAppId=appId}
    function t3Activity():void {service.t3.activityChanged({id:"thread",status:"completed"})}
    function age(key:string):void {service.notifications.entries=service.entries.map(function(r){if(r.key===key){r.ts=Date.now()/1000-400;r.duration=1}return r})}
    function expireHistory():void {service.notifications.history=service.history.map(function(r){r.closed_ts=1;return r});service.pruneHistory()}
    function clearActive():void {service.clear()}
    function clearArchive():void {service.clearHistory()}
    function saveState():void {service.save()}
    function enableNotifications(value:string):void {service.notifications.allowed=value==="on"}
    function setLocked(value:string):void {service.notifications.sessionLocked=value==="on"}
    function setFullscreen(value:string):void {mockFullscreen=value==="on"}
  }
}
''')
        subprocess.run(['dbus-run-session', '--', sys.executable, __file__, str(root)], check=True, timeout=25)
