#!/usr/bin/env bash
# Builds the web app and copies it to site/, which Vercel publishes as it is.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run
python3 - <<'PY'
import hashlib, json, pathlib
root = pathlib.Path('build/web')
# A relative base lets the app run from any folder of a site.
index = root / 'index.html'
index.write_text(index.read_text().replace('<base href="/">', '<base href="./">'))
# Remove what this app never loads: other CanvasKit builds, debug symbols and
# Flutter's own service worker, which would replace sw.js.
files = sorted(str(p.relative_to(root)) for p in root.rglob('*') if p.is_file())
unused = lambda f: (
    f.endswith(('.symbols', '.map')) or f in ('.last_build_id', 'flutter_service_worker.js')
    or f.startswith('canvaskit/') and f not in ('canvaskit/canvaskit.js', 'canvaskit/canvaskit.wasm'))
for f in filter(unused, files):
    (root / f).unlink()
keep = [f for f in files if not unused(f) and f not in ('sw.js', 'index.html')]
digest = hashlib.sha256()
for f in keep + ['index.html']:
    digest.update(f.encode() + (root / f).read_bytes())
sw = root / 'sw.js'
sw.write_text(sw.read_text().replace('__VERSION__', digest.hexdigest()[:12]).replace('__FILES__', json.dumps(['./'] + keep)))
print(len(keep), 'files,', sum((root / f).stat().st_size for f in keep) // 1024, 'KB saved for offline use')
PY
rm -rf site
cp -r build/web site
