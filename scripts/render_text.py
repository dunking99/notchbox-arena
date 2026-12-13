#!/usr/bin/env python3
"""Extract the text a design file actually shows, page by page, by rendering it in headless Chrome.

  python3 scripts/render_text.py path/to/file.html           readable text, one block per page / tab
  python3 scripts/render_text.py path/to/file.html --json    the raw result (for the app / for a model)

It loads the file, reads the visible text, finds the page / tab buttons (groups of sibling buttons whose click changes what is on screen),
clicks through each one (and the sub-tabs inside them) and reads every state. Text the page's script draws is included, because it is
read from the rendered page, not the source.
"""
import html, json, os, re, subprocess, sys, tempfile, urllib.parse

CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
HERE = os.path.dirname(os.path.abspath(__file__))


def render(path, budget_ms=600000):
    target = 'file://' + urllib.parse.quote(os.path.abspath(path))
    url = 'file://' + urllib.parse.quote(os.path.join(HERE, 'render_text_harness.html')) + '?f=' + urllib.parse.quote(target, safe='')
    with tempfile.TemporaryDirectory() as prof:
        r = subprocess.run([CHROME, '--headless=new', '--disable-gpu', '--no-first-run', '--no-default-browser-check', '--allow-file-access-from-files',
                            '--user-data-dir=' + prof, '--virtual-time-budget=%d' % budget_ms, '--dump-dom', url],
                           capture_output=True, text=True, timeout=420, stdin=subprocess.DEVNULL)
    ms = re.findall(r'RESULT_JSON:(\{.*?\}):END_RESULT', html.unescape(r.stdout), re.S)
    if not ms: raise RuntimeError('no result from Chrome (' + (r.stderr[-300:] or 'empty output') + ')')
    return json.loads(ms[-1])


def fmt(res, name):
    pages = res['pages']
    # a line needs a real word to be worth keeping: drops bare numbers, times and symbols ("1", "3:02", "·", "L")
    texts = lambda p: [l['t'] for l in p['lines'] if not l['c'] and re.search(r'[A-Za-z]{3,}', l['t'])]
    ctls = lambda p: [l['t'] for l in p['lines'] if l['c']]
    everywhere = set(texts(pages[0]))
    for p in pages[1:]: everywhere &= set(texts(p))
    out = ['FILE: ' + name, 'TITLE: ' + (res.get('title') or '')]
    groups = [g for g in res.get('controls', []) if len(g.split(' · ')) <= 12 and all(len(x) <= 28 for x in g.split(' · '))]
    if groups: out.append('TAB / BUTTON GROUPS: ' + '   |   '.join(groups))
    if len(pages) > 1 and everywhere: out += ['', 'ON EVERY PAGE:'] + ['  ' + t for t in texts(pages[0]) if t in everywhere]
    seen_ctl = set(ctls(pages[0])) if len(pages) > 1 else set()
    for i, p in enumerate(pages):
        mine = [t for t in texts(p) if not (len(pages) > 1 and t in everywhere)]
        new_ctl = [t for t in dict.fromkeys(ctls(p)) if i == 0 or t not in seen_ctl]
        out += ['', 'PAGE: ' + (' > '.join(p['path']) if p['path'] else ('(opens here)' if len(pages) > 1 else '(single page)'))]
        out += ['  ' + t for t in mine] or ['  (no text)']
        if new_ctl and i: out.append('  buttons: ' + ' · '.join(new_ctl))
        seen_ctl.update(new_ctl)
    if res.get('capped'): out += ['', 'NOTE: this file has a lot of buttons; only the first ones were tried.']
    if not res.get('done'): out += ['', 'NOTE: the page did not finish loading in time; this is a partial result.']
    if res.get('error'): out += ['', 'ERROR: ' + res['error']]
    return '\n'.join(out)


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    if not args: sys.exit(__doc__)
    res = render(args[0])
    print(json.dumps(res, indent=1) if '--json' in sys.argv else fmt(res, os.path.basename(args[0])))
