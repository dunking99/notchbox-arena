import re
FLAT = "<style>.stage,.review,.drawer{display:none!important}body{background:#778899!important}</style>"
GO = "<script>addEventListener('load',()=>setTimeout(()=>{setTab('tray')},50))</script>"
o = open('original-index3.html', encoding='utf-8').read()
m = open('tray-page.html', encoding='utf-8').read()
def put(s, embed):
    s = s.replace('</head>', FLAT + '</head>', 1)
    s = s.rstrip()
    k = s.rindex('</body>')
    s = s[:k] + GO + s[k:]
    if embed: s = s.replace('<html lang="en-GB">', '<html lang="en-GB" class="tray-embed">', 1)
    return s
open('h_orig.html', 'w', encoding='utf-8').write(put(o, False))
open('h_mine.html', 'w', encoding='utf-8').write(put(m, True))
