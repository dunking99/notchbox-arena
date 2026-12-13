#!/usr/bin/env python3
"""Label a design file with a model that never sees page names.  python3 scripts/label_pages.py file.html"""
import json, os, re, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_text as R

MODEL = 'omniroute/agy/gemini-3.5-flash-lite'
PROMPT = """You label HTML UI design files. Below is the visible text of one file, split into anonymous pages (P1, P2...). Sub-pages say which page they sit under. You cannot see the file, and page names have been removed on purpose: judge each page only from its text.
Reply with JSON only:
{"file":"<very short punchy label for the whole file, 2-5 words>",
 "pages":{"P1":"<3-5 word description, or null>", ...}}
Rules:
- Use null for a page whose text is empty or only placeholders/variant numbers/style names. Do NOT invent a description for an empty page.
- Describe what the page actually contains (e.g. "Spotify player cards"), never just repeat its text.
- Every page id must appear in "pages".
"""

def build(res):
    pages = res['pages']
    names = [' > '.join(p['path']) if p['path'] else '(start)' for p in pages]
    tabs = sorted({t for g in res.get('controls', []) for t in g.split(' · ')} | {s for p in pages for s in p['path']}, key=len, reverse=True)
    tabs = [t for t in tabs if len(t) >= 3]
    def clean(p):
        out = []
        for l in p['lines']:
            if l['c']: continue
            t = l['t']
            for n in tabs: t = t.replace(n, ' ')
            t = re.sub(r'^[\s·—\-–:|0-9A-Za-z]{0,3}[·—]\s*', '', t).strip(' ·—-–:')
            if re.search(r'[A-Za-z]{3,}', t) and not re.fullmatch(r'(Group [A-Z]\b.*|[A-Za-z]-?v?\d.*—.*)', t): out.append(t)
        return list(dict.fromkeys(out))
    texts = [clean(p) for p in pages]
    from collections import Counter
    c = Counter(t for ts in texts for t in set(ts))
    common = {t for t, n in c.items() if n >= max(3, 0.4 * len(pages))}
    texts = [[t for t in ts if t not in common] for ts in texts]
    blocks = []
    for i, p in enumerate(pages):
        parent = ''
        if len(p['path']) > 1:
            parent = ' (sub-page of P%d)' % (1 + next(j for j, q in enumerate(pages) if q['path'] == p['path'][:-1]))
        blocks.append('P%d%s:\n%s' % (i + 1, parent, '\n'.join('  ' + t for t in texts[i][:60]) or '  (no text)'))
    return names, '\n\n'.join(blocks)

def label(path):
    res = R.render(path); names, body = build(res)
    r = subprocess.run(['opencode', 'run', '-m', MODEL, '--agent', 'plan', PROMPT + '\n' + body], capture_output=True, text=True, timeout=300, stdin=subprocess.DEVNULL)
    out = re.sub(r'\x1b\[[0-9;]*m', '', r.stdout)
    m = re.search(r'\{.*\}', out, re.S)
    return names, body, json.loads(m.group(0))

if __name__ == '__main__':
    names, body, j = label(sys.argv[1])
    if '--body' in sys.argv: print(body, '\n')
    print('FILE:', j['file'])
    for i, n in enumerate(names): print('  %-45s %s' % (n, j['pages'].get('P%d' % (i + 1))))
