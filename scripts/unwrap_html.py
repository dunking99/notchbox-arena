#!/usr/bin/env python3
"""Remove "Built with Arena" wrappers, keeping the design's own code. The original is only read.

    scripts/unwrap_html.py "Combined.html"          every wrapped tab
    scripts/unwrap_html.py "design.html"            a single wrapped file
    scripts/unwrap_html.py "design.html" -o new.html

The design is taken from a saved copy (a "..._files" folder beside the file) if there
is one, and downloaded from its web address if not. Nothing in it is run.
"""
import argparse, html, pathlib, re, sys, urllib.parse, urllib.request
from html.parser import HTMLParser

sys.dont_write_bytecode = True
sys.path.append(str(pathlib.Path(__file__).resolve().parent))     # python -I leaves it out
from combine_html import FIX

TAB = re.compile(r'(<iframe role="tabpanel"[^>]*?\ssrcdoc=")([^"]*)(")', re.S)
LIMIT = 10_000_000

class Tags(HTMLParser):
    """The real tags in a page (text inside scripts is not mistaken for tags)."""
    def __init__(self, page):
        super().__init__()
        self.found = []
        self.lines = [0] + [m.end() for m in re.finditer('\n', page)]
        self.feed(page)
    def handle_starttag(self, tag, attrs):
        line, col = self.getpos()
        self.found.append((tag, {k: v or '' for k, v in attrs}, self.lines[line - 1] + col, self.get_starttag_text()))

def arena_host(url):
    u = urllib.parse.urlsplit(url)
    return u.hostname if u.scheme == 'https' and (u.hostname or '').endswith('.arena.site') else None

def frame_of(page):
    """The address of the design inside an Arena wrapper, or None if this isn't one."""
    if 'arena.ai' not in page and '.arena.site' not in page: return None
    for tag, a, _, _ in Tags(page).found:
        if tag == 'iframe' and a.get('id') == 'preview-iframe' and a.get('src'): return a['src']

def local(ref, folder):
    """A relative reference as a file inside folder, or None."""
    u = urllib.parse.urlsplit(ref)
    if u.scheme or u.netloc or not u.path or u.path.startswith('/'): return None
    folder = folder.resolve()
    p = (folder / urllib.parse.unquote(u.path)).resolve()
    return p if folder in p.parents and p.is_file() else None

def read(p):
    with open(p, encoding='utf-8-sig', errors='replace', newline='') as h: return h.read()

def saved_copy(host, folder):
    """The newest copy of this web address that a browser saved in a folder beside the file."""
    hits = []
    for p in folder.glob('*_files/saved_resource*.html'):
        m = re.search(r'saved from url=\(\d+\)(\S+)', read(p)[:1000])
        if m and arena_host(m[1]) == host: hits.append(p)
    return max(hits, key=lambda p: p.stat().st_mtime) if hits else None

def download(url):
    host = arena_host(url)
    # asked for the way a frame would ask for it; some hosts serve a different page otherwise
    req = urllib.request.Request(url, headers={'Sec-Fetch-Dest': 'iframe', 'Sec-Fetch-Mode': 'navigate',
        'Referer': f'https://{host}/', 'Accept': 'text/html', 'User-Agent': 'Mozilla/5.0'})
    with urllib.request.urlopen(req, timeout=20) as r:
        if not arena_host(r.geturl()): raise ValueError('it redirected somewhere else')
        if r.headers.get_content_type() != 'text/html': raise ValueError('it did not return a web page')
        data = r.read(LIMIT + 1)
    if len(data) > LIMIT: raise ValueError('the page is too large')
    return data.decode('utf-8', errors='replace')

def relative(ref):
    u = urllib.parse.urlsplit(ref.strip())
    return bool(u.path) and not u.scheme and not u.netloc

def finish(page, root, folder):
    """Put saved stylesheets inside the page, keep other relative links working, fix #links."""
    if folder:
        for tag, a, at, raw in reversed(Tags(page).found):
            if tag != 'link' or 'stylesheet' not in a.get('rel', '').lower().split(): continue
            p = local(a.get('href', ''), folder)
            if not p: continue
            css = read(p)
            if '</style' in css.lower(): continue
            media = f' media="{html.escape(a["media"])}"' if a.get('media') else ''
            page = page[:at] + f'<style{media}>{css}</style>' + page[at + len(raw):]
    tags = Tags(page).found
    needs = any(relative(a[k]) for t, a, _, _ in tags for k in ('src', 'href') if k in a and t != 'base')
    css = ''.join(re.findall(r'<style\b[^>]*>(.*?)</style>', page, re.S | re.I))
    needs = needs or any(relative(m) for m in re.findall(r'url\(\s*["\']?([^"\')]+)', css) if not urllib.parse.unquote(m).startswith('#'))
    if needs and not any(t == 'base' for t, *_ in tags):
        base = f'<base href="{html.escape(root)}">'
        page, n = re.subn(r'<head(\s[^>]*)?>', lambda m: m[0] + base, page, count=1, flags=re.I)
        if not n: page = re.sub(r'^(\s*<!doctype[^>]*>)?', lambda m: m[0] + base, page, count=1, flags=re.I)
    end = list(re.finditer(r'</body>', page, re.I))
    k = end[-1].start() if end else len(page)
    return page[:k] + FIX + page[k:]

def inner(src, folder):
    """The design behind a wrapper's frame, and where it came from."""
    host = arena_host(src)
    if host:
        saved = saved_copy(host, folder)
    else:
        saved = local(src, folder)
        if not saved or saved.suffix.lower() not in ('.html', '.htm'):
            raise ValueError(f'its saved copy is missing: {urllib.parse.unquote(src)}')
    if saved:
        page, root, where = read(saved), saved.parent.as_uri() + '/', f'saved copy in "{saved.parent.name}"'
    else:
        try: page = download(src)
        except (OSError, ValueError) as e:
            raise ValueError(f'no saved copy, and the download failed ({getattr(e, "reason", e)}). '
                             'Open it in a browser, use Save Page As > Complete, save it beside this file, and run this again.')
        root, where = f'https://{host}/', 'downloaded'
    if frame_of(page): raise ValueError('the page inside is another wrapper')
    return finish(page, root, saved.parent if saved else None), where

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('file', type=pathlib.Path, help='a wrapped HTML file, or a combined file')
    ap.add_argument('-o', '--out', type=pathlib.Path, help='output file (default: "<name> unwrapped.html" beside it)')
    a = ap.parse_args()
    if not a.file.is_file(): ap.error(f'not found: {a.file}')
    source = a.file.resolve()
    text = read(source)
    done = skipped = 0

    def unwrap(page, folder, label):
        nonlocal done, skipped
        src = frame_of(page)
        if not src: return None
        # a combined tab remembers the folder its file came from
        for tag, at, _, _ in Tags(page).found:
            if tag == 'base' and at.get('href', '').startswith('file:'):
                folder = pathlib.Path(urllib.request.url2pathname(urllib.parse.urlsplit(at['href']).path))
        try: new, where = inner(src, folder)
        except ValueError as e:
            skipped += 1; print(f'{label}: skipped, {e}'); return None
        done += 1; print(f'{label}: unwrapped ({where})')
        return new

    if TAB.search(text):
        n = 0
        def swap(m):
            nonlocal n
            n += 1
            title = re.search(r'\stitle="([^"]*)"', m[1])
            new = unwrap(html.unescape(m[2]), source.parent, f'tab {n} "{html.unescape(title[1]) if title else ""}"')
            return m[0] if new is None else m[1] + new.replace('&', '&amp;').replace('"', '&quot;') + m[3]
        result = TAB.sub(swap, text)
    else:
        result = unwrap(text, source.parent, source.name)

    if not done:
        sys.exit('nothing saved' if skipped else 'no Arena wrapper found; nothing saved')
    out = (a.out or source.with_name(f'{source.stem} unwrapped.html')).resolve()
    target, n = out, 2
    while True:  # never overwrite
        try:
            with open(target, 'x', encoding='utf-8', newline='') as h: h.write(result)
            break
        except FileExistsError:
            target = out.with_name(f'{out.stem}-{n}{out.suffix}'); n += 1
        except OSError as e:
            sys.exit(f'could not write {target}: {e.strerror}')
    print(f'{target}  ({done} unwrapped{f", {skipped} skipped" if skipped else ""}, {target.stat().st_size / 1e6:.1f} MB)')
    if target.stat().st_size >= 20_000_000: print('note: over 20 MB, so the Design tab cannot save changes to it')

if __name__ == '__main__': main()
