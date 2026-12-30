"""Healthy: the web page answers and every active IMP is up (unless autostart
is off: then the page alone counts, since the nodes are started by hand)."""
import json
import os
import sys
import urllib.request

with urllib.request.urlopen('http://127.0.0.1:18000/api/status', timeout=8) as r:
    status = json.load(r)
imps = [i for i in status['imps'] if i['config'] == 'active']
down = [i['name'] for i in imps if i['state'] != 'up']
print('%d of %d IMPs up' % (len(imps) - len(down), len(imps)), 'down: ' + ', '.join(down) if down else '')
sys.exit(1 if down and os.environ.get('ZOO_AUTOSTART', '1') == '1' else 0)
