#!/usr/bin/env python3
# Builds nano-card.html (the iPod nano 5 v2 design, first variant) from Design/Music/music-lab-5.html.
# The notch embeds it in the Spotify box. Re-run (build.sh does) after editing the lab.
import os
here=os.path.dirname(os.path.abspath(__file__))
t=open(os.path.join(here,'Design/Music/music-lab-5.html')).read()
a="img:'../../Art/Album%20Cover%20-%20Brothers%20in%20Arms.jpg'"
assert t.count(a)==1
t=t.replace(a,"img:'__COVER__'")

def rep(a,b,n=1):
    global t
    assert t.count(a)==n,(a[:80],t.count(a))
    t=t.replace(a,b)
# ---- live-data hooks (all inert until the notch sends real Spotify data: window.LIVE stays false in the lab) ----
rep("const N=TR.length, S={","var N=TR.length, S={")
rep("const next=()=>{","const next=()=>{if(window.LIVE){window.live.cmd('next');return}")
rep("const prev=()=>{","const prev=()=>{if(window.LIVE){window.live.cmd('prev');return}")
rep("if(a==='pp'){st.playing=!st.playing;flash()}","if(a==='pp'){st.playing=!st.playing;flash();window.LIVE&&window.live.cmd('playpause')}")
rep("if(a==='like'){st.liked=!st.liked;toast(st.liked?'Added to Liked Songs':'Removed from Liked Songs')}","if(a==='like'){st.liked=!st.liked;toast(st.liked?'Added to Liked Songs':'Removed from Liked Songs');window.LIVE&&window.live.cmd(st.liked?'like':'unlike')}")
rep("if(a==='shuffle'){st.shuffle=!st.shuffle;toast(st.shuffle?'Shuffle on':'Shuffle off')}","if(a==='shuffle'){st.shuffle=!st.shuffle;toast(st.shuffle?'Shuffle on':'Shuffle off');window.LIVE&&window.live.cmd('shuffle:'+(st.shuffle?1:0))}")
rep("if(a==='menu')toast('Opening Spotify\u2026');","if(a==='menu'){toast('Opening Spotify\u2026');window.LIVE&&window.live.cmd('openspotify')}")
rep("else{st.pos=clamp(st.pos+d/(2*Math.PI)*45,0,T().len);showBig()}","else{st.pos=clamp(st.pos+d/(2*Math.PI)*45,0,T().len);showBig();window.LIVE&&window.live.seek(st.pos)}")
rep("setInterval(()=>{if(st.playing){st.pos+=.25;if(st.pos>=T().len)next();draw()}},250);","setInterval(()=>{if(window.LIVE){draw();return}if(st.playing){st.pos+=.25;if(st.pos>=T().len)next();draw()}},250);")
rep("if(last!==st.i){const cv=q('.nx-cv');","if(last!==st.i+'|'+(window.LV||0)){const cv=q('.nx-cv');")
rep("bg.innerHTML=cover(t,false)}last=st.i}","bg.innerHTML=cover(t,false)}last=st.i+'|'+(window.LV||0)}")
rep("n.st.pos=clamp((e.clientX-r.left)/r.width)*(TR[n.st.i].len-1)};","n.st.pos=clamp((e.clientX-r.left)/r.width)*(TR[n.st.i].len-1);window.LIVE&&window.live.seek(n.st.pos)};",2)
rep("if(a==='shuffle'){set('shuffle',!on);n.st.shuffle=!on}","if(a==='shuffle'){set('shuffle',!on);n.st.shuffle=!on;window.LIVE&&window.live.cmd('shuffle:'+(!on?1:0))}")
rep("set('repeat',v!=='off',v)}","set('repeat',v!=='off',v);window.LIVE&&window.live.cmd('repeat:'+(v==='all'?'context':v==='one'?'track':'off'))}")
rep("if(last!==st.i){qu.style.setProperty","if(last!==st.i+'|'+(window.LV||0)){qu.style.setProperty")
rep("      last=st.i}};","      last=st.i+'|'+(window.LV||0)}};")
rep("e.stopPropagation();n.st.i=+r.dataset.i;n.st.pos=0}","e.stopPropagation();if(window.LIVE){window.live.cmd('skip:'+r.dataset.i);return}n.st.i=+r.dataset.i;n.st.pos=0}")
rep("const L=ly.querySelector('.lyl2'),ps=[...L.children];let lastTr=-1;","const L=ly.querySelector('.lyl2');let ps=[...L.children];let lastTr=-1,lastLV=-1;")
rep("const sync=()=>{const st=n.st,t=TR[st.i],i=Math.floor(st.pos/7)%LY_LINES.length;","const sync=()=>{const st=n.st;if(window.LIVE&&lastLV!==window.LV){lastLV=window.LV;L.innerHTML=window.liveLyr().lines.map(x=>'<p>'+String(x.s).replace(/&/g,'&amp;').replace(/</g,'&lt;')+'</p>').join('');ps=[...L.children]}const t=TR[st.i],i=(window.LIVE?window.liveLyrIdx(st.pos):Math.floor(st.pos/7)%LY_LINES.length);")
rep("if(lastTr!==st.i){ly.style","if(lastTr!==st.i+'|'+(window.LV||0)){ly.style")
rep("lastTr=st.i}","lastTr=st.i+'|'+(window.LV||0)}")
extra='''
<style>
body>*:not(#nanocard):not(script):not(style){display:none!important}
html,body{background:transparent!important;margin:0;overflow:hidden}
#nanocard{position:fixed;inset:0;overflow:hidden}
#nanohost{position:absolute;top:0;left:0;transform-origin:0 0}
.sp-guide{display:none!important}
</style>
<script>
addEventListener('load',()=>{
  const nano=document.querySelector('#p-nano5v2 .nano');if(!nano)return;
  const w=document.createElement('div');w.id='nanocard';w.innerHTML='<div id="nanohost"></div>';document.body.appendChild(w);
  const host=document.getElementById('nanohost');host.appendChild(nano);nano.style.margin='0';nano.style.position='relative';
  try{setNanoColour(nano,'green')}catch(e){}
  const fit=()=>{host.style.transform='none';const r=nano.getBoundingClientRect(),H=innerHeight,W=innerWidth;if(!r.height)return;
    const k=H/r.height;host.style.transform='scale('+k+')';host.style.left=((W-r.width*k)/2)+'px'};
  fit();setTimeout(fit,300);setTimeout(fit,1000);addEventListener('resize',fit);
  // ---- live Spotify bridge: the notch posts {nano:'up',music,spx}; button presses go back as {nanocmd} ----
  const st=nano.st,blank=()=>({t:'',a:'',len:1,img:'',plate:'transparent',acc:'#9aa0aa',c2:'#9aa0aa',c3:'#9aa0aa'});
  while(TR.length<6)TR.push(blank());N=TR.length;
  const C={pos:0,t:performance.now(),playing:false,hold:0,key:''};let SPX=null,sig='',LYR={synced:false,lines:[{t:0,s:''}]};window.LV=0;
  const now=()=>performance.now(),mpos=()=>C.playing?Math.min(TR[0].len||1e9,C.pos+(now()-C.t)/1000):C.pos;
  const setC=(pos,pl)=>{C.pos=pos;C.t=now();C.playing=pl;C.hold=C.t+900};
  const post=c=>parent.postMessage({nanocmd:c},'*');let seekT=0;
  window.live={cmd(c){if(c==='playpause')setC(mpos(),!C.playing);else if(c==='next'||c==='prev')setC(0,C.playing);post(c)},
    seek(pos){setC(pos,C.playing);clearTimeout(seekT);seekT=setTimeout(()=>post('seek:'+(pos/Math.max(1,TR[0].len))),120)}};
  window.liveLyr=()=>LYR;
  window.liveLyrIdx=pos=>{const L=LYR.lines;if(!L.length)return -1;if(LYR.synced){let k=-1;for(let j=0;j<L.length;j++){if(L[j].t<=pos+.2)k=j;else break}return k}
    return Math.min(L.length-1,Math.floor(pos/Math.max(1,TR[0].len)*L.length))};
  const setT=(k,o)=>{Object.assign(TR[k],blank(),o)};
  const music=m=>{
    if(!m){if(C.key!=='none'){C.key='none';setT(0,{t:'Spotify not running',a:'',img:'',plate:'#2a2d33'});setC(0,false);window.LV++}return}
    const key=m.uri||(m.name+'|'+m.artist),n=now(),real=m.pos+(m.playing?Math.max(0,Date.now()/1000-(m.at||Date.now()/1000)):0);
    if(key!==C.key){C.key=key;setT(0,{t:m.name,a:m.artist,len:m.dur||1,img:m.art||'',plate:'#2a2d33'});C.pos=real;C.t=n;C.playing=m.playing;window.LV++;applySpx()}
    else if(n>C.hold&&(m.playing!==C.playing||Math.abs(mpos()-real)>.6)){C.pos=real;C.t=n;C.playing=m.playing}
    TR[0].len=m.dur||1};
  const applySpx=()=>{const x=SPX;if(!x)return;const mine=x.uri&&x.uri===C.key;
    if(mine){if(x.plate){TR[0].plate=x.plate;TR[0].acc=x.acc||TR[0].acc}
      const ly=x.lyrics&&x.lyrics.lines&&x.lyrics.lines.length?x.lyrics:null;
      LYR=ly?{synced:!!ly.synced,lines:ly.lines}:{synced:false,lines:[{t:0,s:x.lyricsState==='none'?'No lyrics found':'Looking for lyrics…'}]};
      st.liked=!!x.liked}
    st.shuffle=!!x.shuffle;
    for(let k=1;k<6;k++){const q=(x.queue||[])[k-1];setT(k,q?{t:q.t,a:q.a,len:200,img:q.img||'',plate:'#2a2d33'}:{})}
    if(!x.connected)setT(1,{t:'Queue unavailable',a:'Connect Spotify in Settings',plate:'#2a2d33'});
    const sh=nano.querySelector('.pill [data-a="shuffle"]'),rp=nano.querySelector('.pill [data-a="repeat"]');
    if(sh)sh.setAttribute('aria-pressed',st.shuffle);
    if(rp){const r=x.repeat||'off';rp.setAttribute('aria-pressed',r!=='off');rp.dataset.s=r==='track'?'one':r==='context'?'all':'off'}
    const s2=JSON.stringify([x.uri,x.plate,x.queue,x.lyricsState,x.lyrics&&x.lyrics.lines&&x.lyrics.lines.length,x.connected]);
    if(s2!==sig){sig=s2;window.LV++}};
  let AUTO=false;
  const applyTint=()=>{const t=SPX&&SPX.tint;if(!AUTO||!t)return;if(t.key&&PAL[t.key])setNanoColour(nano,t.key);else if(t.b2){PAL.auto={n:'Auto',b1:t.b1,b2:t.b2,b3:t.b3};setNanoColour(nano,'auto')}};
  addEventListener('message',e=>{const d=e.data;if(!d||d.nano!=='up')return;
    if(d.colour){AUTO=d.colour==='auto';if(!AUTO&&PAL[d.colour])setNanoColour(nano,d.colour);else applyTint()}
    if(d.music!==undefined){window.LIVE=true;music(d.music)}
    if(d.spx){SPX=d.spx;applySpx();applyTint()}});
  setInterval(()=>{if(!window.LIVE)return;st.pos=Math.min(mpos(),Math.max(0,TR[0].len-.05));st.playing=C.playing},100);
  parent.postMessage({nanoready:true},'*');
});
</script>
</body>'''
i=t.rfind('</body>');t=t[:i]+extra+t[i+7:]
open(os.path.join(here,'nano-card.html'),'w').write(t)
print('nano-card.html',len(t))
