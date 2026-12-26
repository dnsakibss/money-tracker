#!/usr/bin/env bash
# Builds the web app and copies it to site/, which Vercel publishes as it is.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter build web --release --wasm --no-web-resources-cdn
python3 - <<'PY'
import hashlib, json, pathlib, re
root = pathlib.Path('build/web')
# A relative base lets the app run from any folder of a site.
index = root / 'index.html'
index.write_text(index.read_text().replace('<base href="/">', '<base href="./">'))
# The WebAssembly build for Chrome and Edge, and the JavaScript one for the rest.
# skwasm_heavy is only for rare browsers, which fetch it when they need it.
wasm = ['main.dart.wasm', 'main.dart.mjs', 'canvaskit/skwasm.js', 'canvaskit/skwasm.wasm']
js = ['main.dart.js', 'canvaskit/canvaskit.js', 'canvaskit/canvaskit.wasm']
rare = ['canvaskit/skwasm_heavy.js', 'canvaskit/skwasm_heavy.wasm']
# Remove what this app never loads: other engine builds, debug symbols and
# Flutter's own service worker, which would replace sw.js.
files = sorted(str(p.relative_to(root)) for p in root.rglob('*') if p.is_file())
unused = lambda f: (
    f.endswith(('.symbols', '.map')) or f in ('.last_build_id', 'flutter_service_worker.js')
    or f.startswith('canvaskit/') and f not in wasm + js + rare)
for f in filter(unused, files):
    (root / f).unlink()
missing = [f for f in wasm + js + rare if f not in files]
assert not missing, f'Flutter no longer builds {missing}'
keep = [f for f in files if not unused(f) and f not in ('sw.js', 'index.html')]
shared = [f for f in keep if f not in wasm + js + rare]
bootstrap = (root / 'flutter_bootstrap.js').read_text()
check = re.search(r'_flutter\.supportsDart2Wasm\s*=\s*(.+?);\s*$', bootstrap, re.M)
assert check, 'Flutter checks for WebAssembly in another way now'
digest = hashlib.sha256()
for f in keep + ['index.html']:
    digest.update(f.encode() + (root / f).read_bytes())
sw = root / 'sw.js'
text = sw.read_text()
for name, value in {
    '__VERSION__': digest.hexdigest()[:12],
    '__CAN_RUN_WASM__': check[1],
    '__WASM_FILES__': json.dumps(wasm),
    '__JS_FILES__': json.dumps(js),
    '__FILES__': json.dumps(['./'] + shared),
}.items():
    assert name in text, name
    text = text.replace(name, value)
sw.write_text(text)
size = lambda names: sum((root / f).stat().st_size for f in names) // 1024
print('Saved for offline use:', size(shared + wasm), 'KB with WebAssembly,', size(shared + js), 'KB without')
PY
rm -rf site
cp -r build/web site
