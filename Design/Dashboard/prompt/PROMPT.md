# Design brief: the Home page of NotchBox

## What this is
NotchBox is a macOS app that turns the notch into a small dashboard. Hovering the notch drops open a panel with several pages, and **Home** is the first one the user sees. You are designing Home as a **single self-contained HTML file** on a fixed **800 × 343 px** canvas. No external libraries, fonts, images or network requests. Inline everything: HTML, CSS, SVG, canvas and vanilla JS. Use system fonts only.

Your design may also be used as the reference for a design system applied to every other page of the app. So don't just arrange widgets. Invent a system: a clear logic for type, shape, spacing, colour, motion and how information is encoded, which other pages could follow.

## Everything Home must contain
1. **Music player**: a fixed object, supplied as code below. Treat it as a physical thing placed on the page. You may position and scale it (about 85–100%), but you may not restyle or rebuild it.
2. **Device batteries**: four devices, described below. You draw them. Their framing, scale and encoding are yours to design.
3. **System telemetry**: CPU load, memory used out of total, free disk space.
4. **Claude usage**: a 5-hour window and a weekly window. Each has a percentage used and a reset time.
5. **Network**: the Wi-Fi network name, live download and upload speed, a speed-test action, and a NordVPN control (connect / disconnect, choose a country, show connection status).
6. **Dev servers**: a strip of the user's projects that have local dev servers. Each project has one or more ports, each running or stopped. Clicking a port toggles it.

Use this demo data:
- CPU 24%. Memory 13.0 of 16 GB. Disk 15.7 GB free of 245.
- Claude: 5-hour 10%, resets 6:52 pm. Weekly 4%, resets Thu 3:52 pm.
- Wi-Fi "CommunityFibre10Gb_13E17", down 3.2 Mb/s, up 0.4 Mb/s. NordVPN currently disconnected. Countries include United Kingdom, Germany, Japan, United States and Switzerland.
- Dev servers: "Meridian-Primary" (ports 4001 stopped, 5173 running), "instagram-bot-2" (7 ports, all stopped), "Stream Dashboard" (3005 stopped, 5180 running), "More" (47865, 8384, 22000, all running). 5 ports are running in total.

Everything must be present, legible and alive at 800 × 343. Nothing else is required. Anything you add must earn its place.

## What is fixed and what is yours
Only the music player is fixed. **Layout, hierarchy, grid, typography, colour, material, iconography, metaphors, motion, and how each piece of data is visualised are entirely yours.** Don't inherit the arrangement or look of any existing dashboard, widget kit or "system monitor" you have seen.

### The music player (fixed): use this code
It is a drawn green iPod nano (5th generation) with a Spotify-style now-playing screen: album artwork, track title and artist, a progress bar with elapsed and total time, an icon row (lyrics, shuffle, Spotify mark, repeat, queue) and a white click wheel with MENU, previous / next marks, a heart and a green centre button that toggles play / pause. The body is 137 × 319 px and has a transparent surround, so it sits directly on whatever you put behind it. Its green is a given colour in your palette. You can echo it, contrast with it or neutralise it, but you must make a deliberate decision about it. The album art is an abstract stand-in. You may redraw it, but keep the screen's structure.

```html
<!-- iPod nano (5th gen, green) — FIXED OBJECT, 137 x 319 px. Use as-is: you may scale/position it, never restyle or rebuild it. -->
<div id="ipod" style="position:relative;width:137px;height:319px;border-radius:15px;font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;user-select:none;
 background:linear-gradient(90deg,#067a33 0%,#1fbf58 5%,#14a84a 30%,#12a248 70%,#1cbb55 95%,#067a33 100%);
 box-shadow:inset 0 0 0 1px rgba(255,255,255,.28),inset 0 2px 3px rgba(255,255,255,.35),inset 0 -3px 5px rgba(0,50,20,.45)">
 <!-- screen (116 x 177) -->
 <div style="position:absolute;left:10px;top:10px;width:116px;height:177px;border-radius:6px;background:#050505;padding:2px;box-sizing:border-box">
  <div style="position:relative;width:100%;height:100%;border-radius:4px;overflow:hidden;background:linear-gradient(#5d6f94,#3a4259 55%,#25283a)">
   <!-- album art stand-in (draw your own abstract cover) -->
   <svg viewBox="0 0 108 107" style="position:absolute;left:3px;top:4px;width:108px;height:107px;border-radius:2px;box-shadow:0 0 0 1px rgba(255,255,255,.3)">
    <defs><linearGradient id="sk" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#4f7fbf"/><stop offset=".6" stop-color="#8aa9d6"/><stop offset="1" stop-color="#e9a889"/></linearGradient></defs>
    <rect width="108" height="107" fill="url(#sk)"/><circle cx="58" cy="58" r="27" fill="#b9bcc2"/><circle cx="58" cy="58" r="27" fill="none" stroke="#fff" stroke-opacity=".5"/><path d="M40 46q18-14 36 0" stroke="#6d7077" stroke-width="2" fill="none"/>
   </svg>
   <div style="position:absolute;left:0;right:0;top:113px;text-align:center;color:#fff;text-shadow:0 1px 1px rgba(0,0,0,.5)">
    <div style="font:700 10.5px/1.15 'Helvetica Neue',Helvetica,Arial">Brothers in Arms</div><div style="font:500 9px/1.3 'Helvetica Neue',Helvetica,Arial;opacity:.85">Dire Straits</div></div>
   <div style="position:absolute;left:4px;right:4px;top:139px;display:flex;align-items:center;gap:4px;color:#fff;font:500 8px/1 'Helvetica Neue',Helvetica,Arial">
    <span id="el">2:50</span><div style="flex:1;height:2.5px;border-radius:2px;background:rgba(255,255,255,.35);position:relative"><i id="bar" style="position:absolute;left:0;top:0;bottom:0;width:43%;background:#fff;border-radius:2px"></i></div><span>6:55</span></div>
   <!-- icon row: lyrics, shuffle, Spotify, repeat, queue -->
   <svg viewBox="0 0 108 14" style="position:absolute;left:3px;bottom:3px;width:108px;height:14px;fill:none;stroke:#e9edf6;stroke-width:1.2;stroke-linecap:round;stroke-linejoin:round;opacity:.9">
    <path d="M6 3h9v6h-5l-2.500 2.500V9H6z"/><path d="M28 10h2.500l6-5h2M28 4h2.500l6 5h2M37 2.500l2 1.500-2 1.500M37 8.500l2 1.500-2 1.500"/>
    <circle cx="54" cy="7" r="6" fill="#1ed760" stroke="none"/><path d="M50.500 5.600q3.700-1 7 .5M50.900 7.600q3.100-.8 5.800.4M51.300 9.400q2.500-.5 4.400.3" stroke="#0b0b0b" stroke-width="1" fill="none"/>
    <path d="M72 5.500v-1h8v1.500M80 3.500l1.200 1.500M72 8.500v1h8v-1.500M72 10.500l-1.200-1.500"/><path d="M92 4h9M92 7h6M92 10h5M99 8v4M97 10h4"/>
   </svg>
  </div>
 </div>
 <!-- click wheel (96 px) -->
 <div style="position:absolute;left:20px;top:203px;width:96px;height:96px;border-radius:50%;
  background:radial-gradient(circle at 50% 30%,#fff,#eceef1 60%,#d4d6db);box-shadow:0 1px 2px rgba(0,0,0,.25),inset 0 -2px 4px rgba(0,0,0,.08)">
  <div style="position:absolute;top:8px;left:0;right:0;text-align:center;font:700 6.5px/1 'Helvetica Neue',Helvetica,Arial;letter-spacing:.5px;color:#6a6c72">MENU</div>
  <div style="position:absolute;left:7px;top:44px;font:700 6px/1 Arial;color:#8c8f97">&#9664;&#9664;</div>
  <div style="position:absolute;right:7px;top:44px;font:700 6px/1 Arial;color:#8c8f97">&#9654;&#9654;</div>
  <svg viewBox="0 0 24 24" style="position:absolute;left:41.5px;bottom:6px;width:13px;height:13px;fill:#12a248"><path d="M12 21s-8-5.4-8-11a4.6 4.6 0 0 1 8-3 4.6 4.6 0 0 1 8 3c0 5.600-8 11-8 11z"/></svg>
  <button id="hub" aria-label="play/pause" style="position:absolute;left:24px;top:24px;width:48px;height:48px;border-radius:50%;border:0;padding:0;cursor:pointer;
   background:radial-gradient(circle at 50% 24%,#27c561,#0a9a41 70%,#078236);box-shadow:0 1px 2px rgba(0,60,20,.5),inset 0 1px 1px rgba(255,255,255,.5)"></button>
 </div>
</div>
<script>
// hub toggles play/pause; progress advances while playing
(()=>{let p=true,s=170,L=415;const bar=document.getElementById('bar'),el=document.getElementById('el');
document.getElementById('hub').onclick=()=>p=!p;
setInterval(()=>{if(!p)return;s=(s+1)%L;bar.style.width=(s/L*100)+'%';el.textContent=Math.floor(s/60)+':'+String(s%60).padStart(2,'0')},1000)})();
</script>
```

### The four devices (illustrate them yourself)
Draw each as a clean, recognisable vector illustration (SVG or CSS). No emoji, no generic phone or laptop icons, no photos.
- **MacBook**: an open laptop, front view, with a thin dark aluminium body, a slim black screen bezel with a small notch at the top centre, a lit, colourful wallpaper on the screen, and a thin base with a finger-notch dip at its front edge. About 45%, **charging**.
- **iPhone**: a modern phone, front view, with an edge-to-edge screen, very thin bezel, a small pill-shaped cut-out at the top, and a lit wallpaper. About 15%, **charging** (and low).
- **AirPods case**: a smooth white rounded-rectangle charging case, seen from the front with its lid closed, a horizontal hinge line near the top, and a tiny green status light in the centre. About 68%.
- **AirPods Pro**: the pair, white, upright, stems pointing down, with the soft ear-tip heads on top. 100%.

Each device shows its name (Mac, Phone, Case, Pods), its charge level as a number, and its charging state. A low charge must look clearly different from a healthy one. How the level is encoded, how the four devices are arranged relative to each other and how large they are is up to you. You may use one shared treatment or let each device express its level in its own way, but it must read at a glance.

## The standard I'm holding you to
The failure mode I want to avoid is a design that looks like a competent template: the first layout that comes to mind, a grid of rounded cards, one bar or ring per metric, a gradient, a glow, placeholder-grade icons. If your first idea is the obvious one, treat it as a draft you must beat.

Before you write any code, write a short **design thesis** (5–10 lines) covering:
- the **central idea**: one sentence that explains why every element looks the way it does
- the **three most obvious ways** to design this page, and why you are rejecting each
- the **one thing** someone will remember about it after five seconds

Then build to match the thesis. Cut anything that contradicts it.

## Non-negotiable quality bars
1. **Each data type gets a purpose-built visual form.** For each of the six content groups, ask what the data actually is, how it behaves over time, and what the person needs to read at a glance. Then design a form for exactly that. A generic progress bar or ring is only acceptable if you can justify it for that data. Two different metrics must not simply share one component with different numbers.
2. **Real marks, drawn properly.** Wi-Fi, NordVPN, Claude and anything else with a recognisable identity must be recognisably *that thing*, drawn as faithful vector marks with correct proportions and shapes. No emoji. No unicode glyphs standing in for icons. No generic stand-ins. Where a mark carries a status, make the status part of its form.
3. **Craft you'd notice under a loupe.** Optical alignment, a deliberate type scale, consistent stroke weights and radii, nothing touching that shouldn't, nothing clipped or overflowing. Numerals styled for their role. Every pixel of 800 × 343 should look decided, including the corners and gaps.
4. **Density that's still calm.** There is a lot to show in a small area. Solve it with hierarchy and rhythm, not by shrinking everything. A viewer should find the most important thing instantly, then discover the next layer. Text must be readable at normal laptop distance. Avoid anything under about 9 px.
5. **It's alive.** The page is a live instrument, not a screenshot. Values update on their own (CPU fluctuates, network speed moves). Servers toggle on click. The speed test runs and animates to a result. The VPN goes disconnected → connecting → connected, and the country menu works. Motion must carry meaning, such as showing change, state or time. No decoration for its own sake. Respect `prefers-reduced-motion`.
6. **States, not just the happy path.** Design at least: VPN disconnected / connecting / connected; a device charging vs. low; a server stopped vs. running; Claude usage low vs. near its limit. Each state must look intentionally different, not just a colour swap.
7. **One system.** A restrained palette with a rationale, a type scale, a spacing scale and a shape language, used consistently, so the design could extend to other pages.

## How to work
- Build it, then actually render it at 800 × 343 and inspect screenshots. Check for overlaps, clipping, collisions, weak contrast and anything that looks like a default. If you cannot render, verify every dimension by hand.
- After the first working version, run a **self-critique pass**: list the five weakest things you can see and fix all five before delivering. Repeat if the weaknesses are structural.
- Test every interaction.
- If at any point the design starts to feel like something you've seen before, stop and go back to the thesis.

## Deliverable
One HTML file, plus a short note (under 150 words) stating the central idea, the system rules you invented, and what you would carry over to other pages. Do not explain the obvious.
