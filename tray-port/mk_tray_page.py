#!/usr/bin/env python3
"""Generates tray-page.html from original-index3.html with NO edits to the original's own code.
Only two things are done, both mechanical:
  1. Remove the prototype-only trailing blocks (embedded Swift sources, README, zip tool): lines from the first
     <script type="text/plain" data-file=...> to just before </body>.
  2. Insert one clearly marked CSS block (EMBED) just before </style>, active only under html.tray-embed:
     it hides the page's own notch strip (NotchBox draws that natively) and shifts the panel up by that strip's 33px.
Everything else is byte-for-byte the original."""
import re, sys
src = open('original-index3.html', encoding='utf-8').read()
i = src.index('<script type="text/plain" data-file=')
j = src.rindex('</body>')
out = src[:i] + src[j:]
EMBED = """/* ═══ EMBED (NotchBox host only; added by mk_tray_page.py, not part of the original) ═══ */
html.tray-embed .nb{top:-33px}
html.tray-embed .nb-strip,html.tray-embed .nb-mark{display:none}
"""
k = out.index('</style>')
out = out[:k] + EMBED + out[k:]
# PATCH 1 (requested): clicking an already-selected file again deselects it.
old = "  else { Tr.sel.clear(); Tr.sel.add(id); Tr.anchor = idx; }\n  renderSel();"
new = "  else if (Tr.sel.has(id)) { Tr.sel.delete(id); Tr.anchor = idx; }   /* PATCH: click again to deselect */\n  else { Tr.sel.clear(); Tr.sel.add(id); Tr.anchor = idx; }\n  renderSel();"
assert out.count(old) == 1
out = out.replace(old, new)
# PATCH 2 (requested): AirDrop gets the button's rectangle too, so macOS can anchor its UI to the button like Share.
old = "if (act === 'share' && btn)"
assert out.count(old) == 1
out = out.replace(old, "if ((act === 'share' || act === 'airdrop') && btn)")
# PATCH 3 (requested): Convert works for documents too. Which formats are offered depends on what is selected.
old = "const imgs = n && sel.every(i => i.kind === 'image'), pdfable"
assert out.count(old) == 1
out = out.replace(old, "const imgs = n && convOpts(sel).length > 0, pdfable")
old = "  if (act === 'convert' && !fmt) {\n    const m = $('#convMenu'), r = btn.getBoundingClientRect(), t = $('#tray').getBoundingClientRect();"
assert out.count(old) == 1
out = out.replace(old, "  if (act === 'convert' && !fmt) {\n    const m = $('#convMenu'), r = btn.getBoundingClientRect(), t = $('#tray').getBoundingClientRect();\n    m.innerHTML = convOpts([...Tr.items.filter(i => Tr.sel.has(i.id))]).map(o => `<button data-fmt=\"${o[0]}\">${o[1]}</button>`).join('');")
helper = """/* PATCH 3: formats each kind of file can be converted to; a selection gets the formats every item supports. */
const DOC_EXT = ['docx', 'doc', 'rtf', 'rtfd', 'odt', 'html', 'htm', 'txt', 'md', 'markdown', 'text'];
const extOf = i => ((i.name || '').split('.').pop() || '').toLowerCase();
function convOpts(sel) {
  if (!sel.length) return [];
  const L = { png: 'Convert to PNG', jpeg: 'Convert to JPEG', heic: 'Convert to HEIC', tiff: 'Convert to TIFF', pdf: 'Convert to PDF', docx: 'Convert to Word', wordtxt: 'Convert to Word (text only)', txt: 'Convert to plain text' };
  const per = sel.map(i => {
    const e = extOf(i);
    if (i.kind === 'image') return ['png', 'jpeg', 'heic', 'tiff'];
    if (i.kind === 'pdf') return ['docx', 'txt'];
    if (DOC_EXT.includes(e)) return ['pdf'].concat(e === 'docx' ? [] : ['docx'], ['txt']);
    return [];
  });
  const common = per[0].filter(f => per.every(p => p.includes(f)));
  return common.map(f => [f, f === 'docx' && sel.some(i => i.kind === 'pdf') ? L.wordtxt : L[f]]);
}
"""
old = "function renderSel() {"
assert out.count(old) == 1
out = out.replace(old, helper + old)
open('tray-page.html', 'w', encoding='utf-8').write(out)
print('tray-page.html', len(src), '->', len(out), 'bytes')
