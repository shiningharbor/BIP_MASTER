"""Idempotent platform configuration. Run after flutter create. Python 3.9+."""
from pathlib import Path
import plistlib
import xml.etree.ElementTree as ET
root=Path(__file__).resolve().parents[1]
ns='http://schemas.android.com/apk/res/android'
a=lambda key:f'{{{ns}}}{key}'
ET.register_namespace('android',ns)
manifest=root/'android/app/src/main/AndroidManifest.xml'
if manifest.exists():
    tree=ET.parse(manifest); m=tree.getroot(); app=m.find('application')
    if app is None: raise RuntimeError('Android application not found')
    for perm in ['RECORD_AUDIO','VIBRATE','WAKE_LOCK','FOREGROUND_SERVICE','FOREGROUND_SERVICE_MEDIA_PLAYBACK']:
        name='android.permission.'+perm
        if not any(n.get(a('name'))==name for n in m.findall('uses-permission')):
            m.insert(0,ET.Element('uses-permission',{a('name'):name}))
    app.set(a('label'),'TempoForge')
    activity=next((n for n in app.findall('activity') if n.get(a('name')) in ['.MainActivity','com.ryanheise.audioservice.AudioServiceActivity']),None)
    if activity is None: raise RuntimeError('MainActivity not found')
    activity.set(a('name'),'com.ryanheise.audioservice.AudioServiceActivity')
    service='com.ryanheise.audioservice.AudioService'
    if not any(n.get(a('name'))==service for n in app.findall('service')):
        el=ET.SubElement(app,'service',{a('name'):service,a('foregroundServiceType'):'mediaPlayback',a('exported'):'true'})
        filt=ET.SubElement(el,'intent-filter');ET.SubElement(filt,'action',{a('name'):'android.media.browse.MediaBrowserService'})
    receiver='com.ryanheise.audioservice.MediaButtonReceiver'
    if not any(n.get(a('name'))==receiver for n in app.findall('receiver')):
        el=ET.SubElement(app,'receiver',{a('name'):receiver,a('exported'):'true'});filt=ET.SubElement(el,'intent-filter');ET.SubElement(filt,'action',{a('name'):'android.intent.action.MEDIA_BUTTON'})
    ET.indent(tree,space='    ');tree.write(manifest,encoding='utf-8',xml_declaration=True)
for folder in ['ios','macos']:
    path=root/folder/'Runner/Info.plist'
    if path.exists():
        with path.open('rb') as f: data=plistlib.load(f)
        data['NSMicrophoneUsageDescription']='TempoForge usa el micrófono para detectar la afinación.'
        if folder=='ios': data['UIBackgroundModes']=list(dict.fromkeys(data.get('UIBackgroundModes',[])+['audio']))
        with path.open('wb') as f: plistlib.dump(data,f,sort_keys=False)
for name in ['DebugProfile','Release']:
    path=root/'macos/Runner'/f'{name}.entitlements'
    if path.exists():
        with path.open('rb') as f:data=plistlib.load(f)
        data['com.apple.security.device.audio-input']=True
        data['com.apple.security.files.user-selected.read-only']=True
        with path.open('wb') as f:plistlib.dump(data,f)
print('Platform permissions configured. Review native minimum deployment targets before building.')
