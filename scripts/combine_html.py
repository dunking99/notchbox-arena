#!/usr/bin/env python3
"""Combine HTML files into one tabbed HTML file. The originals are only read.

    scripts/combine_html.py a.html b.html c.html
    scripts/combine_html.py a.html b.html -o both.html --names "First" "Second"

Each file is copied into its own frame, so styles and scripts cannot clash.
Later edits to an original do not update the combined file.
"""
import argparse, html, pathlib, re, sys

# in a srcdoc frame "#x" links resolve against the outer page, so scroll to them instead
FIX = """<script>document.addEventListener('click',function(e){var a=e.target.closest&&e.target.closest('a[href^="#"]');if(!a||e.defaultPrevented)return;e.preventDefault();var id=decodeURIComponent(a.getAttribute('href').slice(1)),t=id&&(document.getElementById(id)||document.getElementsByName(id)[0]);t?t.scrollIntoView():scrollTo(0,0)});</script>"""

PAGE = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>@TITLE@</title>
<style>
html,body{margin:0;height:100%;overflow:hidden;background:#111}
body{display:flex;flex-direction:column;font:13px -apple-system,BlinkMacSystemFont,sans-serif}
nav{display:flex;gap:4px;padding:8px 10px;border-bottom:1px solid #2a2a2a;overflow-x:auto;flex:none}
nav button{font:inherit;color:#999;background:none;border:0;border-radius:7px;padding:6px 12px;cursor:pointer;white-space:nowrap;max-width:240px;overflow:hidden;text-overflow:ellipsis;flex:none}
nav button:hover{color:#eee}
nav button[aria-selected=true]{color:#fff;background:#2c2c2e}
main{position:relative;flex:1}
iframe{position:absolute;inset:0;width:100%;height:100%;border:0;visibility:hidden;background:#fff}
iframe.on{visibility:visible}
</style>
</head>
<body>
<nav role="tablist">@TABS@</nav>
<main>
@FRAMES@
</main>
<script>
var b=[].slice.call(document.querySelectorAll('nav button')),f=document.querySelectorAll('main>iframe');
b.forEach(function(x,i){x.onclick=function(){b.forEach(function(y,j){y.setAttribute('aria-selected',i===j);f[j].classList.toggle('on',i===j)})}});
</script>
</body>
</html>
"""

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('files', nargs='+', type=pathlib.Path, help='HTML files, in tab order')
    ap.add_argument('-o', '--out', type=pathlib.Path, help='output file (default: "Combined.html" beside the first file)')
    ap.add_argument('--names', nargs='+', help='tab names, one per file (default: the file names)')
    a = ap.parse_args()
    if len(a.files) < 2: ap.error('give at least two files')
    if a.names and len(a.names) != len(a.files): ap.error('--names needs one name per file')
    missing = [str(p) for p in a.files if not p.is_file()]
    if missing: ap.error('not found: ' + ', '.join(missing))
    out = (a.out or a.files[0].parent / 'Combined.html').resolve()
    tabs, frames = [], []
    for i, p in enumerate(a.files):
        t = p.read_text(encoding='utf-8-sig', errors='replace')
        name = html.escape(a.names[i] if a.names else p.stem)
        folder = p.resolve().parent
        if folder != out.parent:  # keep relative images and stylesheets working
            base = f'<base href="{html.escape(folder.as_uri())}/">'
            t, n = re.subn(r'<head(\s[^>]*)?>', lambda m: m[0] + base, t, count=1, flags=re.I)
            if not n: t = re.sub(r'^(\s*<!doctype[^>]*>)?', lambda m: m[0] + base, t, count=1, flags=re.I)
        end = list(re.finditer(r'</body>', t, re.I))
        k = end[-1].start() if end else len(t)
        t = t[:k] + FIX + t[k:]
        tabs.append(f'<button role="tab" title="{name}" id="t{i}" aria-controls="p{i}" aria-selected="{"true" if i == 0 else "false"}">{name}</button>')
        body = t.replace('&', '&amp;').replace('"', '&quot;')
        frames.append(f'<iframe role="tabpanel" id="p{i}" aria-labelledby="t{i}" title="{name}" class="{"on" if i == 0 else ""}" srcdoc="{body}"></iframe>')
    parts = {'TITLE': html.escape(out.stem), 'TABS': ''.join(tabs), 'FRAMES': '\n'.join(frames)}
    page = re.sub(r'@(TITLE|TABS|FRAMES)@', lambda m: parts[m[1]], PAGE)
    target, n = out, 2
    while True:  # never overwrite
        try:
            with open(target, 'x', encoding='utf-8') as h: h.write(page)
            break
        except FileExistsError:
            target = out.with_name(f'{out.stem}-{n}{out.suffix}'); n += 1
        except OSError as e:
            sys.exit(f'could not write {target}: {e.strerror}')
    print(f'{target}  ({len(a.files)} tabs, {target.stat().st_size / 1e6:.1f} MB)')
    if target.stat().st_size >= 20_000_000: print('note: over 20 MB, so the Design tab cannot save changes to it')

if __name__ == '__main__': main()
