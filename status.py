import plistlib,subprocess
raw=subprocess.check_output(['ioreg','-a','-r','-n','CFPanel'])
if not raw.strip(): raise SystemExit("CFPanel not attached")
devices=plistlib.loads(raw)
for d in devices:
    print('CFPanel',d.get('IORegistryEntryID'),d.get('displayUUID'))
    for label, source in [('Registry', d), ('Service properties', d.get('HIDEventServiceProperties',{}))]:
        print(label, source.get('PrimaryUsagePage'), source.get('PrimaryUsage'), source.get('DeviceUsagePairs'))
    values={k:v for src in [d,d.get('HIDEventServiceProperties',{})] for k,v in src.items() if k.startswith('CF7')}
    print(values)
    records = plistlib.loads(subprocess.check_output(
        ['hidutil', 'dump', 'services', '-f', 'xml']))['ServiceRecords']
    for record in records:
        if record.get('IORegistryEntryID') != d['IORegistryEntryID']:
            continue
        print('Primary usage:', record.get('PrimaryUsagePage'), record.get('PrimaryUsage'))
        print('HID usage pairs:', record.get('DeviceUsagePairs'))
        print('HID event counts:', record.get('EventTypeCounts', {}))
        plugin = record.get('ServicePluginDebug', {})
        print('Plugin events:', plugin.get('EventCount'), 'notifications:', plugin.get('NotificationCount'))
