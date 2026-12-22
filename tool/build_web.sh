#!/bin/sh
# Builds the PWA into build/web for Cloudflare Pages (see PWA_IMPLEMENTATION_PLAN.md, D10).
#
# Environment: DEFINES (defines file), BASE_HREF (default /), CSP_MODE
# (enforce | report, default enforce; report only to debug a policy change).
#
# Only SUPABASE_URL and SUPABASE_ANON_KEY are compiled into the public bundle:
# unless DEFINES points at a file, config.web.json is regenerated from
# config.json with just those two keys, so test credentials never reach the web.
set -eu
cd "$(dirname "$0")/.."

if [ -z "${DEFINES:-}" ]; then
  DEFINES=config.web.json
  if [ ! -f config.json ]; then
    echo "error: config.json not found (copy config.example.json)" >&2
    exit 1
  fi
  python3 - "$DEFINES" <<'EOF'
import json
import sys

source = json.load(open('config.json'))
keys = ('SUPABASE_URL', 'SUPABASE_ANON_KEY')
missing = [key for key in keys if not str(source.get(key, '')).strip()]
if missing:
    sys.exit('error: config.json is missing ' + ', '.join(missing))
with open(sys.argv[1], 'w') as out:
    json.dump({key: source[key] for key in keys}, out, indent=2)
EOF
fi

# Files the web build cannot work without (see web/vendor/README.md).
for required in web/sqlite3.wasm web/sqflite_sw.js \
  web/vendor/zxing-library-0.19.1.min.js \
  web/vendor/zxing-wasm-reader-3.1.4.js web/vendor/zxing_reader-3.1.4.wasm \
  web/vendor/supabase-js-2.121.0.js web/oauth/consent/index.html \
  web/oauth/consent/consent.js; do
  if [ ! -s "$required" ]; then
    echo "error: missing $required (see web/vendor/README.md)" >&2
    exit 1
  fi
done

if ! flutter --version | grep -q 'Flutter 3.13.9'; then
  echo "warning: expected Flutter 3.13.9 (see toolchain constraints)" >&2
fi

# Start clean: Flutter lists every file already in build/web in the service
# worker's RESOURCES, including a _headers copied there by a previous run.
# Flutter 3.13 also keeps web_plugin_registrant.dart in .dart_tool/flutter_build
# and does not regenerate it when a plugin is added, so a new plugin (geolocator
# on 2026-10-14) fails with MissingPluginException on the web until it is cleared.
rm -rf build/web .dart_tool/flutter_build

flutter build web --release \
  --web-renderer canvaskit \
  --no-web-resources-cdn \
  --base-href "${BASE_HREF:-/}" \
  --dart-define-from-file="$DEFINES"

# Fill the CSP: Supabase origin from the same defines the app uses, and
# hashes of index.html's inline scripts. The default (enforce) sends
# Content-Security-Policy; CSP_MODE=report sends it report-only, which logs
# violations without blocking anything.
python3 - "$DEFINES" "${CSP_MODE:-enforce}" <<'EOF'
import base64
import hashlib
import json
import re
import sys
from urllib.parse import urlsplit

url = urlsplit(json.load(open(sys.argv[1]))['SUPABASE_URL'])
origin = f'{url.scheme}://{url.netloc}'
headers = open('tool/hosting/_headers').read()
headers = headers.replace('__SUPABASE_WS_ORIGIN__', f'wss://{url.netloc}')
headers = headers.replace('__SUPABASE_ORIGIN__', origin)
page = open('build/web/index.html', encoding='utf-8').read()
inline = re.findall(r'<script>(.*?)</script>', page, re.S)
hashes = ' '.join(
    "'sha256-%s'" % base64.b64encode(hashlib.sha256(body.encode()).digest()).decode()
    for body in inline)
headers = headers.replace('__INLINE_SCRIPT_HASHES__', hashes)
if sys.argv[2] == 'enforce':
    headers = headers.replace('Content-Security-Policy-Report-Only:',
                              'Content-Security-Policy:')
elif sys.argv[2] != 'report':
    sys.exit('error: CSP_MODE must be report or enforce')
if '__SUPABASE' in headers or '__INLINE' in headers:
    sys.exit('error: unfilled placeholder in _headers')
open('build/web/_headers', 'w').write(headers)
EOF
# Settings for the Claude connector's consent page (web/oauth/consent,
# MCP_CONNECTOR.md): the same public Supabase URL and anon key the app uses.
# Written after the Flutter build so the service worker does not list it.
python3 - "$DEFINES" <<'EOF'
import json
import sys

source = json.load(open(sys.argv[1]))
config = {
    'supabaseUrl': source['SUPABASE_URL'],
    'supabaseAnonKey': source['SUPABASE_ANON_KEY'],
}
with open('build/web/oauth/consent/config.js', 'w') as out:
    out.write('window.AL_WAHAT_CONSENT_CONFIG = %s;\n' % json.dumps(config))
EOF
# Tree label links (/t/<token>, tool/hosting/_redirects). Copied after the
# Flutter build so the service worker does not list it, like _headers.
cp tool/hosting/_redirects build/web/_redirects
# Push handlers (web/push_sw.js, NOTIFICATIONS_PLAN.md): Flutter regenerates
# its service worker on every build, so the import is added here each time.
printf "\n// Web push handlers (tool/build_web.sh).\nimportScripts('push_sw.js');\n" \
  >> build/web/flutter_service_worker.js
if ! grep -q "importScripts('push_sw.js')" build/web/flutter_service_worker.js \
  || [ ! -s build/web/push_sw.js ]; then
  echo "error: push handlers missing from the service worker" >&2
  exit 1
fi
if grep -q '"_headers"\|"_redirects"' build/web/flutter_service_worker.js; then
  echo "error: _headers or _redirects is listed in the service worker RESOURCES" >&2
  exit 1
fi

du -sh build/web
