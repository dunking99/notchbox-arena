import type { TopProjectItem, TopConversationItem } from "@/db/schema";

export interface WeeklyTelemetryData {
  weekCode: string;
  weekNumber: number;
  dateRangeShort: string;
  monthLabel: string;
  fullDateLabel: string;
  weeklyPct: number;
  fiveHourPct: number;
  fiveHourReset: string;
  fiveHourLeft: string;
  weeklyResetDay: string;
  weeklyResetDate: string;
  totalTokensM: number;
  limitTokensM: number;
  avgDailyTokensM: number;
  deltaPrevWeekPct: number;
  projectedResetPct: number;
  headroomPct: number;
  headroomTokensM: number;
  opusPct: number;
  sonnetPct: number;
  haikuPct: number;
  sessionsCount: number;
  tokensPerSessionK: number;
  peakDayLabel: string;
  peakHourLabel: string;
  avgPeakHourLabel: string;
  windowsStarted: number;
  windowsActive: number;
  windowsMaxed: number;
  cacheHitPct: number;
  thinkingTokensPct: number;
  filesTouched: number;
  deepFocusHoursAvg: number;
  dailyTokensM: number[];
  dailyCumPct: number[];
  matrixWeeks: number[][];
  matrixCaps: number[];
  windowBars: number[];
  topProjects: TopProjectItem[];
  topConversations: TopConversationItem[];
}

export interface StudyDefinition {
  studyNumber: number;
  slug: string;
  title: string;
  subtitle: string;
  family: "thin-divider" | "column-box" | "column-bottom-box";
  familyIndex: number;
  tag: string;
  stripWidth: number;
  starred: boolean;
  isPinnedToHome: boolean;
  notes: string;
}

export const INITIAL_WEEKLY_SNAPSHOTS: WeeklyTelemetryData[] = [
  {
    weekCode: "W48",
    weekNumber: 48,
    dateRangeShort: "23–29",
    monthLabel: "Nov",
    fullDateLabel: "23–29 Nov 2026",
    weeklyPct: 78,
    fiveHourPct: 71,
    fiveHourReset: "resets 18:40",
    fiveHourLeft: "2h 14m",
    weeklyResetDay: "Mon 09:00",
    weeklyResetDate: "30 Nov",
    totalTokensM: 11.4,
    limitTokensM: 14.6,
    avgDailyTokensM: 1.63,
    deltaPrevWeekPct: 12,
    projectedResetPct: 82,
    headroomPct: 18,
    headroomTokensM: 2.6,
    opusPct: 47,
    sonnetPct: 40,
    haikuPct: 13,
    sessionsCount: 34,
    tokensPerSessionK: 335,
    peakDayLabel: "Thu",
    peakHourLabel: "15:00",
    avgPeakHourLabel: "15:10",
    windowsStarted: 18,
    windowsActive: 13,
    windowsMaxed: 4,
    cacheHitPct: 84,
    thinkingTokensPct: 64,
    filesTouched: 142,
    deepFocusHoursAvg: 4.2,
    dailyTokensM: [1.8, 2.4, 1.1, 3.2, 2.0, 0.6, 0.3],
    dailyCumPct: [8, 21, 33, 48, 60, 70, 78],
    matrixWeeks: [
      [38, 52, 30, 64, 45, 22, 16],
      [42, 58, 34, 70, 50, 26, 18],
      [48, 62, 40, 74, 55, 30, 22],
      [52, 68, 44, 80, 60, 34, 26],
      [56, 72, 48, 86, 66, 38, 30],
    ],
    matrixCaps: [58, 64, 70, 74, 78],
    windowBars: [
      78, 55, 92, 100, 44, 70, 60, 100, 38, 66, 84, 52, 74, 100, 48, 80, 100, 58,
    ],
    topProjects: [
      { name: "NotchBox", pct: 38, tokensM: 4.3, sessions: 14, primaryModel: "Opus 5.5" },
      { name: "Dissertation", pct: 27, tokensM: 3.1, sessions: 9, primaryModel: "Opus 5.5" },
      { name: "graphify", pct: 16, tokensM: 1.8, sessions: 6, primaryModel: "Sonnet 5.5" },
      { name: "Research", pct: 11, tokensM: 1.3, sessions: 3, primaryModel: "Sonnet 5.5" },
      { name: "Other", pct: 8, tokensM: 0.9, sessions: 2, primaryModel: "Haiku 4.5" },
    ],
    topConversations: [
      { id: "c1", title: "notch-strip-12-studies", project: "NotchBox", pct: 21, tokensM: 2.4, turns: 48, model: "Opus 5.5" },
      { id: "c2", title: "ch4-methodology-draft", project: "Dissertation", pct: 17, tokensM: 1.9, turns: 39, model: "Opus 5.5" },
      { id: "c3", title: "ast-force-layout-v2", project: "graphify", pct: 12, tokensM: 1.4, turns: 27, model: "Sonnet 5.5" },
      { id: "c4", title: "lit-synthesis-matrix", project: "Research", pct: 9, tokensM: 1.1, turns: 19, model: "Sonnet 5.5" },
    ],
  },
  {
    weekCode: "W47",
    weekNumber: 47,
    dateRangeShort: "16–22",
    monthLabel: "Nov",
    fullDateLabel: "16–22 Nov 2026",
    weeklyPct: 70,
    fiveHourPct: 54,
    fiveHourReset: "resets 21:00",
    fiveHourLeft: "3h 40m",
    weeklyResetDay: "Mon 09:00",
    weeklyResetDate: "23 Nov",
    totalTokensM: 10.2,
    limitTokensM: 14.6,
    avgDailyTokensM: 1.46,
    deltaPrevWeekPct: 8,
    projectedResetPct: 74,
    headroomPct: 26,
    headroomTokensM: 3.8,
    opusPct: 41,
    sonnetPct: 45,
    haikuPct: 14,
    sessionsCount: 29,
    tokensPerSessionK: 351,
    peakDayLabel: "Tue",
    peakHourLabel: "16:00",
    avgPeakHourLabel: "15:45",
    windowsStarted: 16,
    windowsActive: 11,
    windowsMaxed: 2,
    cacheHitPct: 81,
    thinkingTokensPct: 58,
    filesTouched: 118,
    deepFocusHoursAvg: 3.8,
    dailyTokensM: [1.5, 2.7, 1.4, 1.9, 1.6, 0.7, 0.4],
    dailyCumPct: [10, 28, 38, 51, 62, 67, 70],
    matrixWeeks: [
      [34, 48, 28, 58, 40, 20, 14],
      [38, 52, 30, 64, 45, 22, 16],
      [42, 58, 34, 70, 50, 26, 18],
      [48, 62, 40, 74, 55, 30, 22],
      [52, 68, 44, 80, 60, 34, 26],
    ],
    matrixCaps: [54, 58, 64, 70, 74],
    windowBars: [
      62, 84, 70, 100, 48, 64, 52, 76, 40, 58, 90, 44, 68, 100, 50, 66, 72, 46,
    ],
    topProjects: [
      { name: "Dissertation", pct: 35, tokensM: 3.6, sessions: 11, primaryModel: "Opus 5.5" },
      { name: "NotchBox", pct: 31, tokensM: 3.2, sessions: 10, primaryModel: "Opus 5.5" },
      { name: "graphify", pct: 19, tokensM: 1.9, sessions: 5, primaryModel: "Sonnet 5.5" },
      { name: "Research", pct: 10, tokensM: 1.0, sessions: 2, primaryModel: "Sonnet 5.5" },
      { name: "Other", pct: 5, tokensM: 0.5, sessions: 1, primaryModel: "Haiku 4.5" },
    ],
    topConversations: [
      { id: "c1", title: "ch3-empirical-models", project: "Dissertation", pct: 23, tokensM: 2.3, turns: 52, model: "Opus 5.5" },
      { id: "c2", title: "apple-battery-ribbons", project: "NotchBox", pct: 18, tokensM: 1.8, turns: 34, model: "Opus 5.5" },
      { id: "c3", title: "webgl-edge-bundling", project: "graphify", pct: 13, tokensM: 1.3, turns: 25, model: "Sonnet 5.5" },
      { id: "c4", title: "corpus-cleaning-py", project: "Research", pct: 8, tokensM: 0.8, turns: 16, model: "Haiku 4.5" },
    ],
  },
  {
    weekCode: "W46",
    weekNumber: 46,
    dateRangeShort: "09–15",
    monthLabel: "Nov",
    fullDateLabel: "09–15 Nov 2026",
    weeklyPct: 64,
    fiveHourPct: 48,
    fiveHourReset: "resets 19:15",
    fiveHourLeft: "1h 55m",
    weeklyResetDay: "Mon 09:00",
    weeklyResetDate: "16 Nov",
    totalTokensM: 9.4,
    limitTokensM: 14.6,
    avgDailyTokensM: 1.34,
    deltaPrevWeekPct: -5,
    projectedResetPct: 67,
    headroomPct: 33,
    headroomTokensM: 4.8,
    opusPct: 52,
    sonnetPct: 33,
    haikuPct: 15,
    sessionsCount: 26,
    tokensPerSessionK: 361,
    peakDayLabel: "Wed",
    peakHourLabel: "14:00",
    avgPeakHourLabel: "14:30",
    windowsStarted: 14,
    windowsActive: 10,
    windowsMaxed: 3,
    cacheHitPct: 87,
    thinkingTokensPct: 69,
    filesTouched: 96,
    deepFocusHoursAvg: 3.5,
    dailyTokensM: [1.2, 1.6, 2.8, 1.5, 1.3, 0.6, 0.4],
    dailyCumPct: [8, 19, 38, 49, 58, 62, 64],
    matrixWeeks: [
      [30, 44, 26, 52, 36, 18, 12],
      [34, 48, 28, 58, 40, 20, 14],
      [38, 52, 30, 64, 45, 22, 16],
      [42, 58, 34, 70, 50, 26, 18],
      [48, 62, 40, 74, 55, 30, 22],
    ],
    matrixCaps: [50, 54, 58, 64, 70],
    windowBars: [
      54, 72, 100, 82, 40, 60, 100, 68, 35, 50, 78, 42, 100, 64, 46, 58, 62, 38,
    ],
    topProjects: [
      { name: "NotchBox", pct: 42, tokensM: 3.9, sessions: 12, primaryModel: "Opus 5.5" },
      { name: "graphify", pct: 25, tokensM: 2.4, sessions: 7, primaryModel: "Sonnet 5.5" },
      { name: "Dissertation", pct: 21, tokensM: 2.0, sessions: 5, primaryModel: "Opus 5.5" },
      { name: "Research", pct: 8, tokensM: 0.7, sessions: 1, primaryModel: "Haiku 4.5" },
      { name: "Other", pct: 4, tokensM: 0.4, sessions: 1, primaryModel: "Haiku 4.5" },
    ],
    topConversations: [
      { id: "c1", title: "notch-hover-spring-physics", project: "NotchBox", pct: 25, tokensM: 2.3, turns: 44, model: "Opus 5.5" },
      { id: "c2", title: "dagre-cluster-solver", project: "graphify", pct: 16, tokensM: 1.5, turns: 31, model: "Sonnet 5.5" },
      { id: "c3", title: "ch2-theoretical-frame", project: "Dissertation", pct: 14, tokensM: 1.3, turns: 28, model: "Opus 5.5" },
      { id: "c4", title: "nordvpn-cli-telemetry", project: "NotchBox", pct: 9, tokensM: 0.8, turns: 18, model: "Haiku 4.5" },
    ],
  },
];

export const INITIAL_STUDIES: StudyDefinition[] = [
  // GROUP I: THIN DIVIDER (01 - 04)
  {
    studyNumber: 1,
    slug: "almanac",
    title: "Almanac",
    subtitle: "Editorial digest. Serif headline, vertical model ribbon, project ledger, rhythm bars.",
    family: "thin-divider",
    familyIndex: 1,
    tag: "THIN DIVIDER · EDITORIAL",
    stripWidth: 152,
    starred: true,
    isPinnedToHome: true,
    notes: "Warm editorial balance. Vertical model bar pairs cleanly with the 3 project bars.",
  },
  {
    studyNumber: 2,
    slug: "instrument",
    title: "Instrument",
    subtitle: "Precision gauges. Chronometer arc dial, twin sub-rings (5h & windows), segmented mix.",
    family: "thin-divider",
    familyIndex: 2,
    tag: "THIN DIVIDER · INSTRUMENT",
    stripWidth: 142,
    starred: true,
    isPinnedToHome: false,
    notes: "Horological feel. The 13/18 radial window tick ring communicates 5h window usage without text clutter.",
  },
  {
    studyNumber: 3,
    slug: "river",
    title: "River",
    subtitle: "The week as flow. Continuous 7-day streamgraph of model shares and daily volume.",
    family: "thin-divider",
    familyIndex: 3,
    tag: "THIN DIVIDER · STREAM",
    stripWidth: 158,
    starred: false,
    isPinnedToHome: false,
    notes: "Organic vertical river immediately shows Thursday's volume swell and Opus dominance.",
  },
  {
    studyNumber: 4,
    slug: "solar-dial",
    title: "Solar Dial",
    subtitle: "Circadian polar clock. 24-hour radial rose of token bursts, deep focus arc & peak vector.",
    family: "thin-divider",
    familyIndex: 4,
    tag: "THIN DIVIDER · CIRCADIAN",
    stripWidth: 154,
    starred: true,
    isPinnedToHome: false,
    notes: "Replaces basic peak-hour text with a 24-petal polar clock highlighting the 14:00–17:00 focus cluster.",
  },

  // GROUP II: COLUMN BOX (05 - 08)
  {
    studyNumber: 5,
    slug: "calendar",
    title: "Calendar",
    subtitle: "The week as hours. A 7-day × 12-slot temporal heatmap matrix in a dedicated column box.",
    family: "column-box",
    familyIndex: 1,
    tag: "COLUMN BOX · TEMPORAL",
    stripWidth: 152,
    starred: false,
    isPinnedToHome: false,
    notes: "2-hour cell matrix makes Thursday 15:00 peak and weekend cooldown instantly legible.",
  },
  {
    studyNumber: 6,
    slug: "constellation",
    title: "Constellation",
    subtitle: "The week as a gravity map. Top projects orbiting the 11.4M weekly core.",
    family: "column-box",
    familyIndex: 2,
    tag: "COLUMN BOX · SPATIAL",
    stripWidth: 152,
    starred: true,
    isPinnedToHome: false,
    notes: "Spatial node sizing encodes project share (NotchBox 38%, Dissertation 27%, graphify 16%) inside a 78% orbit arc.",
  },
  {
    studyNumber: 7,
    slug: "forecast",
    title: "Forecast",
    subtitle: "The week as a horizon. Cumulative burn-up curve, sage headroom cone & 18 window capsules.",
    family: "column-box",
    familyIndex: 3,
    tag: "COLUMN BOX · HORIZON",
    stripWidth: 158,
    starred: true,
    isPinnedToHome: false,
    notes: "Shows both run-out pace (82% projected vs 100% ceiling) and all 18 5-hour windows started.",
  },
  {
    studyNumber: 8,
    slug: "mosaic",
    title: "Mosaic",
    subtitle: "Transcript strata. Marimekko treemap of top conversations paired with cache warmth & thinking effort.",
    family: "column-box",
    familyIndex: 4,
    tag: "COLUMN BOX · TRANSCRIPTS",
    stripWidth: 162,
    starred: false,
    isPinnedToHome: false,
    notes: "Surfaces ~/notchbox JSONL insights: top 4 conversation threads, 84% warm cache hit, 64% thinking tokens.",
  },

  // GROUP III: COLUMN BOX + HORIZONTAL BOX AT BOTTOM (09 - 12)
  {
    studyNumber: 9,
    slug: "blueprint",
    title: "Blueprint",
    subtitle: "Dimensioned schematic column + continuous 18-window impulse timeline across the bottom box.",
    family: "column-bottom-box",
    familyIndex: 1,
    tag: "COLUMN + BOTTOM · SCHEMATIC",
    stripWidth: 162,
    starred: true,
    isPinnedToHome: false,
    notes: "Splitting the 5-hour window timeline into the horizontal bottom box frees the schematic column for crisp specs.",
  },
  {
    studyNumber: 10,
    slug: "loom",
    title: "Loom",
    subtitle: "Alluvial model-to-project silk weave in the column + 7-day token velocity capsules along the bottom.",
    family: "column-bottom-box",
    familyIndex: 2,
    tag: "COLUMN + BOTTOM · ALLUVIAL",
    stripWidth: 160,
    starred: true,
    isPinnedToHome: false,
    notes: "Column links Opus/Sonnet/Haiku directly to projects; bottom box aligns 7 daily token bars beneath M–S.",
  },
  {
    studyNumber: 11,
    slug: "seismograph",
    title: "Seismograph",
    subtitle: "7-day joyplot ridgeline waveforms in the column + top 4 conversation thread capsules at the bottom.",
    family: "column-bottom-box",
    familyIndex: 3,
    tag: "COLUMN + BOTTOM · RIDGELINE",
    stripWidth: 158,
    starred: false,
    isPinnedToHome: false,
    notes: "Stacked daily waveforms show hourly cadence; bottom dock highlights the 4 heaviest individual threads.",
  },
  {
    studyNumber: 12,
    slug: "quotient",
    title: "Quotient",
    subtitle: "Concentric trinity rings (Models, Thinking, Yield) in the column + reset runway gauge at the bottom.",
    family: "column-bottom-box",
    familyIndex: 4,
    tag: "COLUMN + BOTTOM · TRINITY",
    stripWidth: 158,
    starred: true,
    isPinnedToHome: false,
    notes: "Apple-inspired concentric rings in the column paired with a full-width pace & headroom runway at the bottom.",
  },
];

export const INITIAL_NOTCH_HOME_STATE = {
  spotify: {
    isPlaying: true,
    title: "Avril 14th",
    artist: "Aphex Twin",
    album: "Drukqs",
    elapsedSec: 78,
    durationSec: 125,
    device: "Mac mini Studio Speakers",
  },
  devices: [
    { id: "mac", name: "Mac mini M4", kind: "mac", batteryPct: 100, charging: true, detail: "AC Power" },
    { id: "iphone", name: "iPhone 16 Pro", kind: "iphone", batteryPct: 84, charging: true, detail: "MagSafe" },
    { id: "airpods", name: "AirPods Pro", kind: "airpods", batteryPct: 92, charging: false, detail: "Case 76%" },
    { id: "trackpad", name: "Magic Trackpad", kind: "trackpad", batteryPct: 68, charging: false, detail: "Bluetooth" },
  ],
  network: {
    ssid: "Studio-5GHz-Pro",
    vpnConnected: true,
    vpnProvider: "NordVPN",
    vpnNode: "Zurich #CH-142",
    vpnProtocol: "NordLynx",
    pingMs: 11,
    downMbps: 842,
    upMbps: 418,
    weeklyDataGb: 64.8,
  },
  devServers: [
    { id: "s1", name: "notchbox-ui", port: 3000, framework: "Next 16", status: "running", cpuPct: 2.4, memMb: 284 },
    { id: "s2", name: "postgres-17", port: 5432, framework: "Drizzle", status: "running", cpuPct: 0.8, memMb: 142 },
    { id: "s3", name: "graphify-worker", port: 8080, framework: "Rust/Axum", status: "running", cpuPct: 1.1, memMb: 96 },
    { id: "s4", name: "thesis-pdf-watch", port: 4173, framework: "Typst", status: "idle", cpuPct: 0.0, memMb: 48 },
  ],
  telemetry: {
    cpuPct: 19,
    cpuCores: "12-Core (8P + 4E)",
    memUsedGb: 14.8,
    memTotalGb: 24,
    storageUsedGb: 348,
    storageTotalGb: 512,
    thermalState: "Nominal · 39°C",
  },
  folders: [
    { name: "~/notchbox/transcripts", files: 184, size: "412 MB", updated: "2m ago", tag: "JSONL" },
    { name: "~/Dissertation/ch4-drafts", files: 38, size: "86 MB", updated: "41m ago", tag: "TEX/PDF" },
    { name: "~/graphify/crates/core", files: 64, size: "24 MB", updated: "3h ago", tag: "RUST" },
    { name: "~/Desktop/Notch-Studies", files: 12, size: "18 MB", updated: "Just now", tag: "HTML/SVG" },
  ],
  trayItems: [
    { id: "t1", name: "claude-usage-12-studies.html", kind: "HTML Spec", size: "34 KB", pinned: true },
    { id: "t2", title: "NordLynx WireGuard Config", name: "ch142-nord.conf", kind: "Config", size: "4 KB", pinned: true },
    { id: "t3", name: "W48-transcript-summary.json", kind: "Telemetry", size: "128 KB", pinned: false },
    { id: "t4", name: "apple-charge-ribbon-vector.svg", kind: "Vector Asset", size: "12 KB", pinned: false },
  ],
};
