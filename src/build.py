# UULA Toolkit — build (everything comes from src/, the result goes to ../build/, not kept in git).
#   cd src && python3 build.py               # the site: index, tools, runtime, icons, install file (UULA-Toolkit.xml)
#   cd src && python3 build.py --installers  # also the Mac and Windows install zips (when the install file changed)
#   then publish: cp -R ../build/. ..         (GitHub Pages serves the repository root)
#
# Each tool opens LIVE from its own repository: tools/<id>/app.html is a small loader that fetches the newest
# app.html of the tool (e.g. https://zaheralkablawi.github.io/uula-math/app.html), adds the Toolkit parts
# (the "كل الأدوات" bar, one look, tooltips, logos — all in tk-runtime.js) and shows it.
# So a change pushed to a tool's own repository reaches the Toolkit at once, with no Toolkit build.
#
# tools/<id>/bundle.html is the copy saved with the Toolkit, used only when the repository can't be reached.
# Bundles come from the sibling clones (next to this repository: ../uula-math etc.) when they exist, else from src/.
import json, pathlib, re, shutil, subprocess, sys

SRC = pathlib.Path(__file__).resolve().parent
ROOT = SRC.parent            # the repository
OUT = ROOT / 'build'         # the build result (git-ignored); published by copying it to the repository root
shutil.rmtree(OUT, ignore_errors=True)
OUT.mkdir()
PAGES = 'https://zaheralkablawi.github.io/'

# ---------- the tools: id → its live page ----------
TOOLS = {
    'restyle': PAGES + 'uula-restyle/app.html',
    'math': PAGES + 'uula-math/app.html',
    'graph': PAGES + 'uula-graph/app.html',
    'dark': PAGES + 'uula-dark/app.html',
    'cover': PAGES + 'uula-dark/app.html',      # PPT Video Template = UULA Dark's page in "cover" mode
    'shapes': PAGES + 'uula-shapes/app.html',
}

# ---------- Toolkit parts added to every tool ----------
MATH_LOGO = ('<circle cx="16" cy="16" r="12.5" fill="none" stroke="#1f71de" stroke-width="2.6"/>'
             '<path d="M23.5 16.5l-2.4 4.6-4.2-11.1H8.5" fill="none" stroke="#1f71de" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>'
             '<path d=\"M14.6 13.2c-1-.9-3-.6-3 .8 0 1.2 1.5 1.7 2.9 1.3-2.2.4-3.8 1.6-3.5 3.2.3 1.4 2 1.9 3.8 1.4\" fill=\"none\" stroke=\"#1f71de\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>')
GRAPH_LOGO = ('<circle cx="16" cy="16" r="12.5" fill="none" stroke="#1f71de" stroke-width="2.6"/>'
              '<path d="M9 16h14M16 9v14" stroke="#9aa3b0" stroke-width="1.4"/>'
              '<path d="M10.5 9.5c2 9 9 9 11 0" fill="none" stroke="#1f71de" stroke-width="2.4" stroke-linecap="round"/>')
COVER_LOGO = ('<rect x="8.6" y="11" width="14.8" height="10" rx="1.6" fill="#1f71de"/>'
              '<path d="M12 15h8M13.5 18h5" stroke="#fff" stroke-width="1.5" stroke-linecap="round"/>')
DARK_HALF = '<path d="M16 3.5a12.5 12.5 0 0 1 0 25z" fill="#1f71de"/>'
RESTYLE_OLD = '<path fill="#1f71de" d="M16 7.2l2.1 5.6 5.7 2.2-5.7 2.2L16 22.8l-2.1-5.6-5.7-2.2 5.7-2.2z"/><circle cx="22.3" cy="22.3" r="1.9" fill="#1f71de"/>'
RESTYLE_LOGO = '<rect x="10.5" y="9" width="11" height="14" rx="1.6" fill="#1f71de"/><path d="M13 12.5h6M13 15.5h6M13 18.5h3.5" stroke="#fff" stroke-width="1.4" stroke-linecap="round"/>'
# per-tool look fixes (headers line up, one blue, same sizes) — on top of src/theme.css
TOOL_CSS = {
    'dark': '.dbtn{height:30px!important;font-size:13.5px!important;border-radius:8px!important}.sbody b{font-size:13.5px}',
    'cover': '#tPos button,#iPos button{font-weight:600!important}'
             '#tType button{height:auto!important;min-height:26px!important;padding:3px 2px!important;font-size:11.5px!important}',
    'math': 'body{font-size:14px}h1{margin-right:0!important;position:relative;left:2px}',
    'graph': ':root{--bg:#f3f5f8;--line:#d9dfe7;--fg:#18212e;--muted:#5d6878;--accent:#1f71de}'
             'body>footer,#app>footer,footer{font-size:11.5px!important;color:#5d6878!important;text-align:center}.brand{position:relative;right:4px}',
    'restyle': '.ib.lang{color:#5d6878;font-weight:600;font-size:.8rem}header h1{margin-right:4px}',
}
read = lambda p: p.read_text(encoding='utf8')
TIPS = read(SRC / 'tips.js')
NOTICE = read(SRC / 'update-notice.js')
SCRIPTS = (read(SRC / 'menu-icons.js') + read(SRC / 'home-bar.js') + TIPS + NOTICE).replace('</script', '<\\/script')
PARTS = {'THEME': read(SRC / 'theme.css'), 'TOOL_CSS': TOOL_CSS, 'SCRIPTS': SCRIPTS,
         'MATH_LOGO': MATH_LOGO, 'GRAPH_LOGO': GRAPH_LOGO, 'COVER_LOGO': COVER_LOGO, 'DARK_HALF': DARK_HALF,
         'RESTYLE_OLD': RESTYLE_OLD, 'RESTYLE_LOGO': RESTYLE_LOGO}
runtime = read(SRC / 'runtime.js').replace('/*TK_PARTS*/', 'var P = ' + json.dumps(PARTS, ensure_ascii=False) + ';')
(OUT / 'tk-runtime.js').write_text(runtime, encoding='utf8')
print('tk-runtime.js', len(runtime))


# ---------- bundles (the saved copies) ----------
def inline(folder, parts, extra=None):
    t = read(folder / 'app.template.html')
    for key, val in (extra or {}).items():
        t = t.replace('/*' + key + '*/', val)
    for key, f in parts:
        t = t.replace('/*' + key + '*/', read(folder / f).replace('</script', '<\\/script'))
    return t


def sibling(repo):
    p = ROOT.parent / repo / 'app.html'
    return read(p) if p.exists() else None


dark = sibling('uula-dark') or inline(SRC / 'dark', [('I18N', 'i18n.js'), ('JSZIP', 'jszip.min.js'), ('ENGINE', 'engine.js'), ('APP', 'app.js')],
                                      {'MODE': '', 'TITLE': 'UULA Dark', 'SUB': 'Dark'})
BUNDLES = {
    'restyle': sibling('uula-restyle') or inline(SRC / 'restyle', [('JSZIP', 'jszip.min.js'), ('ASSETS', 'assets.js'), ('ENGINE', 'engine.js'),
                                                                   ('TEMPLATES', 'templates.js'), ('WORD', 'word.js'), ('APP', 'app.js')]),
    'math': sibling('uula-math') or read(SRC / 'math' / 'app.html'),
    'graph': sibling('uula-graph') or read(SRC / 'graph' / 'app.html'),
    'dark': dark,
    'cover': dark,
    'shapes': sibling('uula-shapes') or read(SRC / 'shapes' / 'app.html'),
}
# keep src/math and src/graph in step with the bundles
for k, f in [('math', SRC / 'math' / 'app.html'), ('graph', SRC / 'graph' / 'app.html'), ('shapes', SRC / 'shapes' / 'app.html')]:
    f.parent.mkdir(exist_ok=True)
    if not f.exists() or BUNDLES[k] != read(f): f.write_text(BUNDLES[k], encoding='utf8')

LOADER = '''<!doctype html>
<html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Cache-Control" content="no-cache"><title>UULA Toolkit</title>
<style>body{{margin:0;height:100vh;display:grid;place-items:center;background:#f3f5f8;color:#9aa3b0;font:13px -apple-system,"Segoe UI",sans-serif}}</style>
</head><body>…
<script>
// UULA Toolkit — opens {tool} from its own repository (newest version), see tk-runtime.js
window.TK_TOOL = {tool_js}; window.TK_SRC = {src_js};
(function () {{ var s = document.createElement('script'); s.src = '../../tk-runtime.js?v=' + Date.now(); document.head.appendChild(s); }})();
</script>
</body></html>
'''
for tool, src in TOOLS.items():
    d = OUT / 'tools' / tool
    d.mkdir(parents=True, exist_ok=True)
    (d / 'bundle.html').write_text(BUNDLES[tool], encoding='utf8')
    (d / 'app.html').write_text(LOADER.format(tool=tool, tool_js=json.dumps(tool), src_js=json.dumps(src)), encoding='utf8')
    print(f'tools/{tool}: loader -> {src}  (bundle {len(BUNDLES[tool])})')

# PPT Video Template opens UULA Dark's page from this folder: its slide templates live here
tpl = OUT / 'tools' / 'cover' / 'templates'
shutil.rmtree(tpl, ignore_errors=True)
shutil.copytree(SRC / 'cover-templates', tpl)
# + any template UULA Dark has that is missing here (e.g. a new cover type), so its thumbnails/slides never 404
_dark_tpl = ROOT.parent / 'uula-dark' / 'templates'
if _dark_tpl.is_dir():
    for f in _dark_tpl.iterdir():
        if f.is_file() and not (tpl / f.name).exists():
            shutil.copy2(f, tpl / f.name); print('cover template from uula-dark:', f.name)

# ---------- PDF (UULA PDF app, not a Toolkit tool since Dec 2026): the helper's files on the site (UULA PDF.app, made on the Mac by install-mac.command) ----------
# pdf/helper/core.js is downloaded by the helper at every export (newest work, no reinstall); the zip installs the helper.
def ascii_js(t):  # the helper reads core.js on the Mac: keep it pure ASCII
    return ''.join(c if ord(c) < 128 else ('\\u%04x' % ord(c) if ord(c) < 0x10000 else
                   '\\u%04x\\u%04x' % (0xD800 + ((ord(c) - 0x10000) >> 10), 0xDC00 + ((ord(c) - 0x10000) & 0x3FF))) for c in t)
PDF = OUT / 'pdf'
(PDF / 'helper').mkdir(parents=True)
for f in ('go.html',):
    shutil.copy(SRC / 'pdf' / f, PDF / f)
core = ascii_js(read(SRC / 'pdf' / 'helper' / 'core.js'))
(PDF / 'helper' / 'core.js').write_text(core, encoding='ascii')
shutil.copy(SRC / 'pdf' / 'helper' / 'icon.png', PDF / 'helper' / 'icon.png')   # the Dock icon while the app runs
import zipfile
H = SRC / 'pdf' / 'helper'
for zname, files in (('UULA-PDF-Mac.zip', [('install-mac.command', H), ('uninstall-mac.command', H), ('UULA PDF.applescript', H), ('icon.png', H),
                                          ('core.js', None), ('README.txt', H)]),
                     ('UULA-PDF-Windows.zip', [('Install-UULA-PDF.cmd', H / 'win'), ('Uninstall-UULA-PDF.cmd', H / 'win'), ('install.ps1', H / 'win'),
                                              ('uula-pdf.ps1', H / 'win'), ('launch.vbs', H / 'win'), ('icon.ico', H / 'win'), ('core.js', None), ('README.txt', H / 'win')])):
    with zipfile.ZipFile(PDF / zname, 'w', zipfile.ZIP_DEFLATED) as z:
        for f, d in files:
            info = zipfile.ZipInfo('UULA PDF/' + f, (2026, 1, 1, 0, 0, 0))
            info.external_attr = (0o755 if f.endswith(('.command', '.sh')) else 0o644) << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(info, core if d is None else (d / f).read_bytes())
print('pdf: page, go.html, helper/core.js, UULA-PDF-Mac.zip, UULA-PDF-Windows.zip')

# ---------- home page: shared menu icons and tooltips (between the markers) ----------
h = read(SRC / 'index.html')
mi = '/*MI*/\n' + read(SRC / 'menu-icons.js') + '/*MI-END*/\n'
h = re.sub(r'/\*MI\*/\n(?:.*?/\*MI-END\*/\n)?', lambda m: mi, h, count=1, flags=re.S)
tl = '/*TL*/\n' + read(SRC / 'tools-list.js') + '/*TL-END*/\n'
h = re.sub(r'/\*TL\*/\n(?:.*?/\*TL-END\*/\n)?', lambda m: tl, h, count=1, flags=re.S)
tips = "/*TIPS*/\nwindow.TK_TOOL = 'home';\n" + (TIPS + NOTICE).replace('</script', '<\\/script') + '/*TIPS-END*/\n'
h = re.sub(r'/\*TIPS\*/\n(?:.*?/\*TIPS-END\*/\n)?', lambda m: tips, h, count=1, flags=re.S)
(OUT / 'index.html').write_text(h, encoding='utf8')
print('index.html: menu icons and tooltips updated')

# ---------- the rest of the site: loader, logo and icons ----------
shutil.copy(SRC / 'taskpane.html', OUT / 'taskpane.html')
(OUT / '.nojekyll').write_text('')
for f in (SRC / 'assets').iterdir():
    if f.is_file(): shutil.copy(f, OUT / f.name)
shutil.copytree(SRC / 'assets' / 'icons', OUT / 'icons')
(OUT / 'mac').mkdir()
for f in ('README.txt', 'install-mac.command', 'uninstall-mac.command', 'update-mac.sh', 'install.sh'):
    shutil.copy(SRC / 'mac' / f, OUT / 'mac' / f)

# ---------- the install file (ribbon buttons) ----------
subprocess.run([sys.executable, str(SRC / 'build_manifest.py')], check=True)

# ---------- version.json: the newest install file, for the "install again" notice (update-notice.js) ----------
# notify_after: a new VERSION waits NOTIFY_DAYS before the notice shows, so the automatic update (1.7.0.0+) can bring it first.
# It is kept from the published version.json while VERSION stays the same.
import datetime
NOTIFY_DAYS = 3
VERSION = re.search(r"VERSION = '([0-9.]+)'", read(SRC / 'build_manifest.py')).group(1)
old = {}
try: old = json.loads(read(ROOT / 'version.json'))
except Exception: pass
after = old.get('notify_after') if old.get('version') == VERSION else (
    datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(days=NOTIFY_DAYS)).strftime('%Y-%m-%dT%H:%M:%SZ')
(OUT / 'version.json').write_text(json.dumps({'version': VERSION, 'notify_after': after,
    'mac': PAGES + 'uula-toolkit/mac/UULA-Toolkit-Mac.zip', 'windows': PAGES + 'uula-toolkit/windows/UULA-Toolkit-Windows.zip'}, indent=1) + '\n', encoding='utf8')
print('version.json', VERSION, 'notice after', after)

# ---------- the install zips (only with --installers: needed when the install file changed) ----------
if '--installers' in sys.argv:
    import zipfile
    zp = OUT / 'mac' / 'UULA-Toolkit-Mac.zip'
    with zipfile.ZipFile(zp, 'w', zipfile.ZIP_DEFLATED) as z:
        for f in ('UULA-Toolkit.xml', 'install-mac.command', 'uninstall-mac.command', 'update-mac.sh', 'README.txt'):
            info = zipfile.ZipInfo('UULA-Toolkit/' + f, (2026, 1, 1, 0, 0, 0))
            info.external_attr = (0o755 if f.endswith(('.command', '.sh')) else 0o644) << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(info, (OUT / 'mac' / f).read_bytes())
    print('mac/UULA-Toolkit-Mac.zip')
    subprocess.run(['sh', str(SRC / 'windows' / 'build.sh')], check=True)
