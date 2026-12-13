#!/usr/bin/env python3
"""Extract the text of an HTML design file and (optionally) have an OpenCode model label it.

  python3 scripts/label_design.py path/to/file.html            print the extracted text (what the model would be sent)
  python3 scripts/label_design.py path/to/file.html --label    send it to the model and print its labels

Static only: it reads the HTML source, it does not run the page, so content that a script draws when you click a tab is not in the text.
"""
import re, sys, subprocess, time, os
from html.parser import HTMLParser

class P(HTMLParser):
    """Reads the HTML (not the running page). Groups visible text and buttons by the nearest named panel."""
    def __init__(s):
        super().__init__(convert_charrefs=True); s.skip = 0; s.scripts = []; s.title = ''; s.in_title = False; s.stack = []
        s.panels = {'(page)': {'controls': [], 'text': []}}; s.cur = '(page)'; s.in_ctl = 0; s.buf = []
    def handle_starttag(s, tag, a):
        a = dict(a)
        if tag in ('script', 'style'): s.skip += 1; s.buf = []; s.kind = tag
        if tag == 'title': s.in_title = True
        if tag in ('br', 'img', 'input', 'meta', 'link', 'hr', 'path', 'circle', 'rect', 'line'): return
        s.stack.append(tag)
        name = a.get('data-page') or a.get('id') or a.get('aria-label')
        if name and tag in ('div', 'section', 'main', 'article', 'nav', 'aside', 'dialog') and len(s.stack) <= 6:
            s.cur = name; s.panels.setdefault(name, {'controls': [], 'text': []})
        if tag in ('button', 'a') or a.get('role') == 'tab': s.in_ctl += 1
    def handle_endtag(s, tag):
        if tag in ('script', 'style') and s.skip:
            s.skip -= 1
            if tag == 'script': s.scripts.append(''.join(s.buf))
        if tag == 'title': s.in_title = False
        if tag in ('button', 'a') and s.in_ctl: s.in_ctl -= 1
        if tag in s.stack:
            while s.stack and s.stack.pop() != tag: pass
    def handle_data(s, d):
        if s.skip: s.buf.append(d); return
        t = re.sub(r'\s+', ' ', d).strip()
        if s.in_title: s.title += d
        if t: s.panels[s.cur]['controls' if s.in_ctl else 'text'].append(t)

CODE = re.compile(r'^[.#\[\-:]|[{};=<>\\]|\$\{|px\b|rgba?\(|function|https?:|gradient\(|\.\w{2,4}$|^[a-z]+(-[a-z]+)+$|^[a-z]+[A-Z]\w*$|^\w+\(|\)\.|^(Arrow\w+|Enter|Escape|Tab|Space|Backspace)$|^(M|m|L|l|C|c)[\d. -]')
def human(v):
    """True for strings that read like text a person would see (a name, label or sentence), False for code, CSS, ids, colours, paths."""
    v = v.strip()
    if len(v) < 3 or CODE.search(v) or not re.search(r'[A-Za-z]{3,}', v): return False
    if ' ' not in v: return bool(re.match(r'^[A-Z][A-Za-z0-9&\'·-]+$', v))      # a lone lowercase word is almost always code
    return not (v == v.lower() and len(v.split()) <= 3 and not re.search(r'[,.!?]', v))   # "gap off", "sec cs": class names
STR = re.compile(r"""(?<![\w$])(['"`])((?:(?!\1)[^\\\n]|\\.){3,300})\1""")
OBJ = re.compile(r'\{[^{}]*\}')

def script_text(scripts):
    """Pairs the strings of each small record ({name:'N25 · Black', model:'iPod classic…', note:'…'}) into one line; the rest become a list."""
    records, used, seen = [], set(), set()
    for sc in scripts:
        for m in OBJ.finditer(sc):
            vals = [v.strip() for _, v in STR.findall(m.group(0)) if human(v)]
            if not vals: continue
            used.update(vals)
            line = vals[0] + (': ' + '. '.join(x.rstrip('.') for x in vals[1:]) + '.' if len(vals) > 1 else '')
            if line not in seen: seen.add(line); records.append(line)
    loose = []
    for sc in scripts:
        for _, v in STR.findall(sc):
            v = v.strip()
            if v not in used and v not in seen and human(v): seen.add(v); loose.append(v)
    return [r for r in records if ': ' in r], [r for r in records if ': ' not in r] + loose

def extract(path, cap=12000):
    p = P(); p.feed(open(path, errors='ignore').read())
    out = ['FILE: ' + os.path.basename(path), 'TITLE: ' + re.sub(r'\s+', ' ', p.title).strip(), '']
    empty = []
    for name, d in p.panels.items():
        if d['controls']: out.append('BUTTONS (%s): %s' % (name, ' · '.join(dict.fromkeys(d['controls']))))
        if d['text']: out.append('TEXT (%s): %s' % ('page header' if name == '(page)' else name, ' '.join(d['text'])))
        if not d['controls'] and not d['text'] and name != '(page)': empty.append(name)
    if empty: out.append('EMPTY IN THE HTML (their content is drawn by the script): ' + ', '.join(empty))
    pairs, rest = script_text(p.scripts)
    if pairs: out += ['', 'ITEMS DRAWN BY THE SCRIPT (name: details):'] + ['- ' + x for x in pairs]
    if rest: out += ['', 'OTHER TEXT THE SCRIPT SHOWS:'] + ['- ' + x for x in rest]
    return '\n'.join(out)[:cap]

MODEL = 'omniroute/agy/gemini-3.5-flash-lite'
PROMPT = """You label HTML UI design files for a macOS notch app. Below is ALL the text extracted from one file (not the file itself; you cannot open it).
Give the file a specific label "Category - Specific" reflecting all of it, and a label for each page/tab you can identify.
Categories: Music, Video, Finance, Devices, Weather, System, Network, Productivity, Icons and assets, Dashboard, Other.
Be concrete (name products/devices). If a page has no text, say so and infer only from its name, marking it "inferred".
Reply as JSON only: {"file_label":"...","pages":[{"page":"...","label":"...","basis":"text|name only"}]}

"""
if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    if not args: sys.exit(__doc__)
    text = extract(args[0])
    if '--label' not in sys.argv: print(text); sys.exit()
    t = time.time()
    r = subprocess.run(['opencode', 'run', '-m', MODEL, '--agent', 'plan', PROMPT + text], capture_output=True, text=True, timeout=170, stdin=subprocess.DEVNULL)
    print(re.sub(r'\x1b\[[0-9;]*m', '', r.stdout).strip()); print('\n(%.1fs, model %s)' % (time.time() - t, MODEL), file=sys.stderr)
