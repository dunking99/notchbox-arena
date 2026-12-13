"use client";

import { useState } from "react";

type Layout = "divider" | "column" | "split";
type Filter = "all" | Layout;
type Point = [number, number];

type Study = {
  id: number;
  title: string;
  subtitle: string;
  layout: Layout;
  label: string;
};

const studies: Study[] = [
  { id: 1, title: "Almanac", subtitle: "An editorial digest of the week.", layout: "divider", label: "EDITORIAL" },
  { id: 2, title: "Instrument", subtitle: "Allowance, windows, and a steady hand.", layout: "divider", label: "GAUGES" },
  { id: 3, title: "River", subtitle: "Seven days, flowing through three models.", layout: "divider", label: "FLOW" },
  { id: 4, title: "Pulse", subtitle: "A quiet read on when the work happened.", layout: "divider", label: "RHYTHM" },
  { id: 5, title: "Ledger", subtitle: "A compact, legible weekly account.", layout: "column", label: "ACCOUNTING" },
  { id: 6, title: "Calendar", subtitle: "The week mapped by hour, not headline.", layout: "column", label: "TEMPORAL" },
  { id: 7, title: "Constellation", subtitle: "Projects orbiting the week’s total.", layout: "column", label: "SPATIAL" },
  { id: 8, title: "Forecast", subtitle: "Actual pace, projected finish, room left.", layout: "column", label: "FORECAST" },
  { id: 9, title: "Mosaic", subtitle: "A proportional map of where tokens went.", layout: "split", label: "ALLOCATION" },
  { id: 10, title: "Windows", subtitle: "Five-hour windows, treated as sessions.", layout: "split", label: "CAPACITY" },
  { id: 11, title: "Cadence", subtitle: "Daily tempo beside the work mix.", layout: "split", label: "DAILY PACE" },
  { id: 12, title: "Docket", subtitle: "The week’s leading conversations, ranked.", layout: "split", label: "CONVERSATIONS" },
];

const filters: { id: Filter; label: string; count: number }[] = [
  { id: "all", label: "All studies", count: 12 },
  { id: "divider", label: "Thin divider", count: 4 },
  { id: "column", label: "Column box", count: 4 },
  { id: "split", label: "Column + base", count: 4 },
];

const modelShares = [
  { short: "Opus", name: "Opus 5.5", share: 47, tokens: "5.36M", color: "opus" },
  { short: "Sonnet", name: "Sonnet 5.5", share: 40, tokens: "4.56M", color: "sonnet" },
  { short: "Haiku", name: "Haiku 4.5", share: 13, tokens: "1.48M", color: "haiku" },
];

const projectShares = [
  { name: "NotchBox", share: 38, tokens: "4.33M" },
  { name: "Dissertation", share: 27, tokens: "3.08M" },
  { name: "graphify", share: 16, tokens: "1.82M" },
  { name: "Research", share: 11, tokens: "1.25M" },
  { name: "Other", share: 8, tokens: "0.91M" },
];

const dailyTokens = [1.2, 1.6, 1.1, 2.4, 2.0, 1.8, 1.3];
const weekdayShort = ["M", "T", "W", "T", "F", "S", "S"];

function BrandMark() {
  return (
    <span className="brand-mark" aria-hidden="true">
      <svg viewBox="0 0 36 36" fill="none">
        <rect x="2" y="2" width="32" height="32" rx="11" fill="#D97757" />
        <path d="M10 12.5h16v2.3H10zm0 5.4h12.1v2.3H10zm0 5.4h8v2.3h-8z" fill="#FFF8F1" />
        <path d="M23.4 21.8 25 24l1.6-2.2 2.6-1.1-2.6-1.1L25 17.4l-1.6 2.2-2.6 1.1z" fill="#FFF8F1" />
      </svg>
    </span>
  );
}

function NavGlyph({ name }: { name: "home" | "folder" | "tray" | "lab" }) {
  if (name === "home") {
    return <svg viewBox="0 0 20 20" aria-hidden="true"><path d="m3 9 7-5.5L17 9v7.5a1 1 0 0 1-1 1h-4v-5H8v5H4a1 1 0 0 1-1-1z" /></svg>;
  }
  if (name === "folder") {
    return <svg viewBox="0 0 20 20" aria-hidden="true"><path d="M2.8 6a1.4 1.4 0 0 1 1.4-1.4h4l1.6 1.7h6a1.4 1.4 0 0 1 1.4 1.4v7.2a1.4 1.4 0 0 1-1.4 1.4H4.2a1.4 1.4 0 0 1-1.4-1.4z" /><path d="M3 8h14" /></svg>;
  }
  if (name === "tray") {
    return <svg viewBox="0 0 20 20" aria-hidden="true"><path d="M3 4.5h14v11H3z" /><path d="M3 11h4l1 2h4l1-2h4" /></svg>;
  }
  return <svg viewBox="0 0 20 20" aria-hidden="true"><path d="M10 2.5 11.8 8l5.7 2-5.7 1.9L10 17.5l-1.8-5.6L2.5 10l5.7-2z" /><path d="m15.8 2 .6 1.8 1.6.6-1.6.6-.6 1.7-.6-1.7-1.6-.6 1.6-.6z" /></svg>;
}

function SparkMark() {
  return (
    <svg viewBox="-40 -40 80 80" aria-hidden="true">
      <path d="M0-29V29M-25-14.5 25 14.5M-25 14.5 25-14.5" stroke="currentColor" strokeWidth="8" strokeLinecap="round" />
    </svg>
  );
}

function ModelTrack({ compact = false }: { compact?: boolean }) {
  return (
    <div className={`model-track-wrap${compact ? " model-track-wrap--compact" : ""}`}>
      <div className="model-track" aria-label="Opus 47 percent, Sonnet 40 percent, Haiku 13 percent">
        <i className="mix-opus" style={{ width: "47%" }} />
        <i className="mix-sonnet" style={{ width: "40%" }} />
        <i className="mix-haiku" style={{ width: "13%" }} />
      </div>
      {!compact && (
        <div className="model-track-legend">
          <span><i className="mix-opus" />O <b>47</b></span>
          <span><i className="mix-sonnet" />S <b>40</b></span>
          <span><i className="mix-haiku" />H <b>13</b></span>
        </div>
      )}
    </div>
  );
}

function RingPane({ studyId }: { studyId: number }) {
  const outerPattern = `outer-hatch-${studyId}`;
  const innerPattern = `inner-hatch-${studyId}`;

  return (
    <aside className="tile-pane ring-pane" aria-label="Current Claude usage">
      <div className="ring-graphic">
        <svg viewBox="0 0 180 180" role="img" aria-label="78 percent weekly and 71 percent five-hour usage">
          <defs>
            <pattern id={outerPattern} width="7" height="7" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
              <path d="M0 0v7" stroke="#A94A2C" strokeWidth="2.2" opacity=".67" />
            </pattern>
            <pattern id={innerPattern} width="7" height="7" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
              <path d="M0 0v7" stroke="#CB7351" strokeWidth="2.2" opacity=".65" />
            </pattern>
          </defs>
          <g transform="rotate(-90 90 90)">
            <circle cx="90" cy="90" r="68" fill="none" stroke="#E9DED2" strokeWidth="9" />
            <circle cx="90" cy="90" r="68" fill="none" stroke="#D97757" strokeWidth="9" pathLength="100" strokeDasharray="59.6 100" strokeLinecap="round" />
            <circle cx="90" cy="90" r="68" fill="none" stroke={`url(#${outerPattern})`} strokeWidth="9" pathLength="100" strokeDasharray="18.4 100" strokeDashoffset="-59.6" strokeLinecap="round" />
            <circle cx="90" cy="90" r="53" fill="none" stroke="#E9DED2" strokeWidth="8" />
            <circle cx="90" cy="90" r="53" fill="none" stroke="#E48F6D" strokeWidth="8" pathLength="100" strokeDasharray="64 100" strokeLinecap="round" />
            <circle cx="90" cy="90" r="53" fill="none" stroke={`url(#${innerPattern})`} strokeWidth="8" pathLength="100" strokeDasharray="7 100" strokeDashoffset="-64" strokeLinecap="round" />
          </g>
        </svg>
        <div className="ring-spark"><SparkMark /></div>
      </div>
      <div className="limit-chips">
        <div className="limit-chip limit-chip--five">
          <span className="limit-icon" aria-hidden="true">
            <svg viewBox="0 0 24 24"><path d="M12 4.5a7.5 7.5 0 1 1-5.3 2.2" /><path d="M12 7.5v5l3 1.8M5 4.5v4h4" /></svg>
          </span>
          <span className="limit-copy"><b>71%</b><small>5-hour · resets 18:40</small></span>
          <span className="limit-tail">2h 14m</span>
        </div>
        <div className="limit-chip limit-chip--week">
          <span className="limit-icon" aria-hidden="true">
            <svg viewBox="0 0 24 24"><rect x="4" y="5.5" width="16" height="15" rx="2.5" /><path d="M8 3.5v4M16 3.5v4M4 10h16" /></svg>
          </span>
          <span className="limit-copy"><b>78%</b><small>weekly · resets Mon 09:00</small></span>
          <span className="limit-tail">W48</span>
        </div>
      </div>
    </aside>
  );
}

const weekRows = [
  [38, 52, 30, 64, 45, 22, 16],
  [42, 58, 34, 70, 50, 26, 18],
  [48, 62, 40, 74, 55, 30, 22],
  [52, 68, 44, 80, 60, 34, 26],
  [56, 72, 48, 86, 66, 38, 30],
];
const weekCaps = [58, 64, 70, 74, 78];

function WeekPane() {
  return (
    <section className="tile-pane week-pane" aria-label="Five-week usage calendar">
      <div className="week-pane-head">
        <span className="week-chevron" aria-hidden="true">‹</span>
        <div className="week-range"><strong>23—29</strong><span>NOV 2026</span></div>
        <span className="week-number">W48</span>
        <span className="week-chevron" aria-hidden="true">›</span>
      </div>
      <div className="week-matrix">
        <div className="week-matrix-head">
          {weekdayShort.map((day, index) => <span key={`${day}-${index}`}>{day}</span>)}
          <span className="week-cap-label">WK</span>
        </div>
        {weekRows.map((row, rowIndex) => (
          <div className="week-matrix-row" key={`week-${rowIndex}`}>
            {row.map((value, dayIndex) => {
              const opacity = 0.18 + (value / 100) * 0.58;
              return (
                <span
                  className={`day-pill${rowIndex === weekRows.length - 1 ? " day-pill--current" : ""}${opacity < 0.38 ? " day-pill--light" : ""}`}
                  key={`day-${rowIndex}-${dayIndex}`}
                  style={{ backgroundColor: `rgba(181, 80, 47, ${opacity.toFixed(2)})` }}
                >
                  {value}
                </span>
              );
            })}
            <span className="week-cap"><i style={{ height: `${weekCaps[rowIndex]}%` }} /></span>
          </div>
        ))}
      </div>
      <div className="week-pane-foot"><span>5-WEEK FOOTPRINT</span><span><i /> CURRENT WEEK</span></div>
    </section>
  );
}

function SummaryPane({ studyId, layout }: { studyId: number; layout: Layout }) {
  return (
    <aside className={`summary-pane summary-pane--${layout}`} aria-label={`${studies[studyId - 1].title} weekly summary`}>
      <StudyPanel studyId={studyId} />
    </aside>
  );
}

function StudyPanel({ studyId }: { studyId: number }) {
  switch (studyId) {
    case 1: return <AlmanacPanel />;
    case 2: return <InstrumentPanel />;
    case 3: return <RiverPanel />;
    case 4: return <PulsePanel />;
    case 5: return <LedgerPanel />;
    case 6: return <CalendarPanel />;
    case 7: return <ConstellationPanel />;
    case 8: return <ForecastPanel />;
    case 9: return <MosaicPanel />;
    case 10: return <WindowsPanel />;
    case 11: return <CadencePanel />;
    default: return <DocketPanel />;
  }
}

function AlmanacPanel() {
  const bars = [38, 55, 43, 100, 82, 74, 54];
  return (
    <div className="panel-content almanac-panel">
      <div className="panel-eyebrow"><span>WEEKLY ALMANAC</span><span>NO. 48</span></div>
      <div className="almanac-total"><strong>11.4</strong><em>M</em><small>TOKENS</small></div>
      <div className="almanac-comparison"><span><b>↑ 12%</b> vs last week</span><span>1.63M / day</span></div>
      <div className="almanac-models">
        <div className="micro-heading"><span>MODEL MIX</span><span>BY TOKENS</span></div>
        <ModelTrack />
      </div>
      <div className="almanac-projects">
        <div className="micro-heading"><span>TOP WORK</span><span>SHARE</span></div>
        {projectShares.slice(0, 3).map((project) => (
          <div className="almanac-project" key={project.name}>
            <div><span>{project.name}</span><b>{project.share}%</b></div>
            <span className="project-track"><i style={{ width: `${project.share}%` }} /></span>
          </div>
        ))}
      </div>
      <div className="almanac-rhythm">
        <div className="micro-heading"><span>WEEKLY RHYTHM</span><span>THU PEAK</span></div>
        <div className="almanac-bars">
          {bars.map((height, index) => <span className={index === 3 ? "is-peak" : ""} key={`almanac-bar-${index}`}><i style={{ height: `${height}%` }} /><small>{weekdayShort[index]}</small></span>)}
        </div>
      </div>
      <div className="almanac-footer"><span>34 sessions · 15:00</span><b><i /> 82% at reset</b></div>
    </div>
  );
}

function InstrumentPanel() {
  return (
    <div className="panel-content instrument-panel">
      <div className="instrument-head"><span>WEEKLY ALLOWANCE</span><b>ON PACE</b></div>
      <div className="instrument-dial">
        <svg viewBox="0 0 180 112" role="img" aria-label="78 percent of weekly allowance used">
          <path d="M20 86 A70 70 0 0 0 160 86" fill="none" stroke="#E8DCCD" strokeWidth="10" strokeLinecap="round" pathLength="100" />
          <path d="M20 86 A70 70 0 0 0 160 86" fill="none" stroke="#D97757" strokeWidth="10" strokeLinecap="round" pathLength="100" strokeDasharray="78 100" />
          <path d="M20 86 A70 70 0 0 0 160 86" fill="none" stroke="#B5502F" strokeWidth="2" strokeLinecap="round" pathLength="100" strokeDasharray="1 6" />
          <circle cx="148" cy="42" r="3.4" fill="#83331D" stroke="#FCF9F3" strokeWidth="1.5" />
          <text x="90" y="63" textAnchor="middle" className="dial-number">78<tspan>%</tspan></text>
          <text x="90" y="78" textAnchor="middle" className="dial-caption">WEEKLY LIMIT</text>
          <text x="19" y="105" className="dial-scale">0</text>
          <text x="153" y="105" className="dial-scale">100</text>
        </svg>
      </div>
      <div className="instrument-readouts">
        <div className="mini-readout">
          <svg viewBox="0 0 44 44" aria-hidden="true">
            <circle cx="22" cy="22" r="16" fill="none" stroke="#E8DCCD" strokeWidth="4" />
            <circle cx="22" cy="22" r="16" fill="none" stroke="#E48F6D" strokeWidth="4" pathLength="100" strokeDasharray="71 100" transform="rotate(-90 22 22)" strokeLinecap="round" />
            <text x="22" y="24.5" textAnchor="middle">71</text>
          </svg>
          <span><b>5-hour</b><small>resets 18:40</small></span>
        </div>
        <div className="window-readout"><div><b>18</b><span>WINDOWS</span></div><div className="window-ticks">{Array.from({ length: 18 }, (_, index) => <i className={[3, 8, 12, 16].includes(index) ? "is-crossed" : ""} key={`window-tick-${index}`} />)}</div><small>4 reached the cap</small></div>
      </div>
      <div className="instrument-mix"><div className="micro-heading"><span>MODEL SHARE</span><span>O / S / H</span></div><ModelTrack compact /></div>
      <div className="instrument-footer"><span>34 SESSIONS</span><span>18% HEADROOM · 2.6M</span></div>
    </div>
  );
}

function curvePath(points: Point[], move = true) {
  if (points.length < 2) return "";
  let path = move ? `M ${points[0][0]} ${points[0][1]}` : "";
  for (let index = 0; index < points.length - 1; index += 1) {
    const previous = points[index - 1] ?? points[index];
    const current = points[index];
    const next = points[index + 1];
    const after = points[index + 2] ?? next;
    const controlOne: Point = [current[0] + (next[0] - previous[0]) / 6, current[1] + (next[1] - previous[1]) / 6];
    const controlTwo: Point = [next[0] - (after[0] - current[0]) / 6, next[1] - (after[1] - current[1]) / 6];
    path += ` C ${controlOne[0].toFixed(1)} ${controlOne[1].toFixed(1)}, ${controlTwo[0].toFixed(1)} ${controlTwo[1].toFixed(1)}, ${next[0].toFixed(1)} ${next[1].toFixed(1)}`;
  }
  return path;
}

function bandPath(upper: Point[], lower: Point[]) {
  const returnPath = [...lower].reverse();
  return `${curvePath(upper)} L ${returnPath[0][0]} ${returnPath[0][1]}${curvePath(returnPath, false)} Z`;
}

function RiverPanel() {
  const xs = [5, 31, 57, 83, 109, 135, 161];
  const heights = [30, 39, 26, 67, 57, 49, 37];
  const top = heights.map((height, index): Point => [xs[index], 51 - height / 2]);
  const bottom = heights.map((height, index): Point => [xs[index], 51 + height / 2]);
  const first = heights.map((height, index): Point => [xs[index], 51 - height / 2 + height * 0.47]);
  const second = heights.map((height, index): Point => [xs[index], 51 - height / 2 + height * 0.87]);

  return (
    <div className="panel-content river-panel">
      <div className="river-head"><span>MODEL FLOW · W48</span><b>11.4M</b></div>
      <div className="river-visual">
        <svg viewBox="0 0 166 104" preserveAspectRatio="none" role="img" aria-label="Daily flow split across Opus, Sonnet, and Haiku">
          <path d={bandPath(top, first)} fill="#83331D" />
          <path d={bandPath(first, second)} fill="#B5502F" />
          <path d={bandPath(second, bottom)} fill="#E48F6D" />
          <path d="M5 51H161" stroke="#fff" strokeOpacity=".36" strokeWidth=".7" strokeDasharray="2 5" />
        </svg>
        <div className="river-day-labels">{weekdayShort.map((day, index) => <span className={index === 3 ? "is-peak" : ""} key={`river-day-${index}`}>{day}</span>)}</div>
      </div>
      <div className="river-legend">
        {modelShares.map((model) => <span key={model.name}><i className={`mix-${model.color}`} /><b>{model.short}</b><em>{model.share}%</em></span>)}
      </div>
      <div className="river-footline"><span><b>1.63M</b> daily mean</span><span>THU <b>2.4M</b></span></div>
      <div className="river-project"><span className="project-orbit-dot" /><span>Largest tributary</span><b>NotchBox · 38%</b></div>
    </div>
  );
}

function PulsePanel() {
  return (
    <div className="panel-content pulse-panel">
      <div className="pulse-head"><span>THE WEEK IN BEATS</span><span>7 ACTIVE DAYS</span></div>
      <div className="pulse-chart-title"><span>DAILY TOKENS</span><b>Thu · 2.4M</b></div>
      <div className="pulse-chart">
        <div className="pulse-average-line"><span>AVG</span></div>
        {dailyTokens.map((value, index) => (
          <div className="pulse-column" key={`pulse-${index}`}>
            <span className="pulse-value">{value.toFixed(1)}</span>
            <i className={index === 3 ? "is-peak" : ""} style={{ height: `${(value / 2.55) * 100}%` }} />
            <small>{weekdayShort[index]}</small>
          </div>
        ))}
      </div>
      <div className="pulse-hour-title"><span>BUSIEST HOURS</span><b>15:00</b></div>
      <div className="pulse-hourline">
        <svg viewBox="0 0 150 34" preserveAspectRatio="none" aria-label="Hourly activity peaks at 15:00">
          <path d="M1 29 C16 28 19 24 30 23 S48 28 59 20 S75 8 87 7 S103 17 113 14 S132 20 149 18" fill="none" stroke="#B5502F" strokeWidth="1.8" strokeLinecap="round" />
          <path d="M1 29 C16 28 19 24 30 23 S48 28 59 20 S75 8 87 7 S103 17 113 14 S132 20 149 18 L149 33 L1 33Z" fill="#D97757" opacity=".1" />
          <circle cx="87" cy="7" r="2.5" fill="#83331D" stroke="#FCF9F3" strokeWidth="1" />
        </svg>
      </div>
      <div className="pulse-time-labels"><span>00</span><span>06</span><span>12</span><span>18</span><span>24</span></div>
      <div className="pulse-footer"><span>34 sessions</span><span>335k / session</span></div>
    </div>
  );
}

function LedgerPanel() {
  const ledgerProjects = projectShares.slice(0, 4);
  return (
    <div className="panel-content ledger-panel">
      <div className="ledger-head"><span>WEEK 48 · 23—29 NOV</span><span className="ledger-status"><i />ON PACE</span></div>
      <div className="ledger-total"><div><strong>11.4</strong><em>M</em><small>TOKENS</small></div><b>↑ 12%</b></div>
      <div className="ledger-sparkline">
        <svg viewBox="0 0 160 28" preserveAspectRatio="none" aria-label="Daily token trend">
          <path d="M2 20 C15 18 17 14 27 16 S42 24 52 18 S67 8 78 7 S94 12 105 10 S121 13 132 14 S148 18 158 16" fill="none" stroke="#B5502F" strokeWidth="1.7" strokeLinecap="round" />
          <circle cx="78" cy="7" r="2.2" fill="#83331D" />
        </svg>
      </div>
      <div className="ledger-projects">
        <div className="micro-heading"><span>PROJECT</span><span>TOKENS · SHARE</span></div>
        {ledgerProjects.map((project) => (
          <div className="ledger-project" key={project.name}>
            <span>{project.name}</span><i className="ledger-leader" /><small>{project.tokens}</small><b>{project.share}%</b>
          </div>
        ))}
      </div>
      <div className="ledger-stats">
        <div><small>SESSIONS</small><b>34</b></div><div><small>PEAK</small><b>15:00</b></div>
        <div><small>WINDOWS</small><b>18 · 4 CAP</b></div><div><small>AVG / DAY</small><b>1.63M</b></div>
      </div>
      <div className="ledger-model"><ModelTrack /><span>OPUS 47 · SONNET 40 · HAIKU 13</span></div>
      <div className="ledger-stamp">82% AT RESET</div>
    </div>
  );
}

const heatCells = Array.from({ length: 84 }, (_, index) => {
  const day = Math.floor(index / 12);
  const hourIndex = index % 12;
  const hour = hourIndex * 2 + 1;
  const dayWeight = [0.88, 1, 0.78, 1.2, 0.92, 0.56, 0.36][day];
  const hourWeight = Math.exp(-Math.pow((hour - 15) / 4.6, 2));
  const pulse = 0.78 + 0.22 * Math.abs(Math.sin((day * 12 + hourIndex) * 1.7));
  const value = dayWeight * Math.max(0.12, hourWeight) * pulse;
  return value;
});

function CalendarPanel() {
  const peak = Math.max(...heatCells);
  return (
    <div className="panel-content calendar-panel">
      <div className="calendar-panel-head"><span>ACTIVITY BY HOUR</span><b>PEAK 15:00</b></div>
      <div className="heatmap-shell">
        <div className="heatmap-hours"><span>00</span><span>06</span><span>12</span><span>18</span></div>
        <div className="heatmap-body">
          <div className="heatmap-days">{["M", "T", "W", "T", "F", "S", "S"].map((day, index) => <span key={`heat-day-${index}`}>{day}</span>)}</div>
          <div className="heatmap-grid" role="img" aria-label="Seven day by twelve time-block activity heatmap">
            {heatCells.map((value, index) => {
              const ratio = value / peak;
              const level = ratio > 0.78 ? 4 : ratio > 0.56 ? 3 : ratio > 0.34 ? 2 : ratio > 0.16 ? 1 : 0;
              return <i className={`heat-level-${level}${index === 43 ? " heat-peak" : ""}`} key={`heat-cell-${index}`} />;
            })}
          </div>
        </div>
      </div>
      <div className="heat-key"><span>LESS</span><i className="heat-level-1" /><i className="heat-level-2" /><i className="heat-level-3" /><i className="heat-level-4" /><span>MORE</span></div>
      <div className="calendar-peak-note"><span className="peak-pin" /><span>Thursday afternoon carries the week.</span></div>
      <div className="calendar-panel-stats"><span><b>34</b> sessions</span><span><b>18</b> windows</span><span><b>4</b> at cap</span></div>
      <div className="calendar-panel-model"><ModelTrack compact /><span>O 47 · S 40 · H 13</span></div>
    </div>
  );
}

function ConstellationPanel() {
  return (
    <div className="panel-content constellation-panel">
      <div className="constellation-head"><span>PROJECT GRAVITY</span><span>11.4M TOK</span></div>
      <svg className="constellation-map" viewBox="0 0 160 166" role="img" aria-label="Project share constellation">
        <circle cx="80" cy="83" r="67" fill="none" stroke="#DCCDBD" strokeWidth="1" strokeDasharray="2 4" />
        <circle cx="80" cy="83" r="48" fill="none" stroke="#E4D7C8" strokeWidth="1" />
        <g stroke="#B5502F" strokeOpacity=".2" strokeWidth="1">
          <line x1="80" y1="83" x2="38" y2="48" /><line x1="80" y1="83" x2="123" y2="52" />
          <line x1="80" y1="83" x2="42" y2="121" /><line x1="80" y1="83" x2="119" y2="119" /><line x1="80" y1="83" x2="84" y2="20" />
        </g>
        <circle cx="80" cy="83" r="22" fill="#D97757" />
        <text x="80" y="81" textAnchor="middle" className="orbit-core">11.4M</text><text x="80" y="90" textAnchor="middle" className="orbit-core-label">WEEK</text>
        <circle cx="38" cy="48" r="17" fill="#F0D5C6" /><text x="38" y="50" textAnchor="middle" className="orbit-value">38%</text><text x="38" y="25" textAnchor="middle" className="orbit-label">NotchBox</text>
        <circle cx="123" cy="52" r="14" fill="#EAC2AC" /><text x="123" y="54" textAnchor="middle" className="orbit-value">27%</text><text x="120" y="31" textAnchor="middle" className="orbit-label">Dissertation</text>
        <circle cx="42" cy="121" r="11" fill="#E48F6D" fillOpacity=".63" /><text x="42" y="123" textAnchor="middle" className="orbit-value">16%</text><text x="42" y="141" textAnchor="middle" className="orbit-label">graphify</text>
        <circle cx="119" cy="119" r="9" fill="#E48F6D" fillOpacity=".42" /><text x="119" y="121" textAnchor="middle" className="orbit-small-value">11</text><text x="119" y="138" textAnchor="middle" className="orbit-label">Research</text>
        <circle cx="84" cy="20" r="5" fill="#E48F6D" fillOpacity=".38" /><text x="103" y="17" className="orbit-small-label">Other 8%</text>
      </svg>
      <div className="constellation-models">
        {modelShares.map((model) => <span key={model.name}><i className={`mix-${model.color}`} />{model.short}<b>{model.share}</b></span>)}
      </div>
      <div className="constellation-foot"><span>TOP FOUR · 92%</span><span>34 SESSIONS</span></div>
    </div>
  );
}

function ForecastPanel() {
  const windowLevels = [0.78, 0.55, 0.92, 1, 0.44, 0.7, 0.6, 1, 0.38, 0.66, 0.84, 0.52, 0.74, 1, 0.48, 0.8, 1, 0.58];
  return (
    <div className="panel-content forecast-panel">
      <div className="forecast-head"><span>PACE / W48</span><b><i /> ON TRACK</b></div>
      <svg className="forecast-chart" viewBox="0 0 180 126" role="img" aria-label="Usage at 78 percent, forecast to 82 percent by reset">
        <defs><linearGradient id="forecast-fill" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stopColor="#D97757" stopOpacity=".28" /><stop offset="1" stopColor="#D97757" stopOpacity=".025" /></linearGradient></defs>
        <path d="M10 102 L10 94 C19 90 23 87 32 82 S47 73 54 72 S70 60 76 57 S91 49 98 46 S113 38 120 36 S136 30 142 28 L142 102Z" fill="url(#forecast-fill)" />
        <path d="M10 102 L164 12" fill="none" stroke="#493D34" strokeOpacity=".23" strokeWidth="1" strokeDasharray="3 4" />
        <path d="M10 94 C19 90 23 87 32 82 S47 73 54 72 S70 60 76 57 S91 49 98 46 S113 38 120 36 S136 30 142 28" fill="none" stroke="#B5502F" strokeWidth="2" strokeLinecap="round" />
        <path d="M142 28 L164 24" fill="none" stroke="#B5502F" strokeOpacity=".58" strokeWidth="1.7" strokeDasharray="3 3" />
        <circle cx="142" cy="28" r="3" fill="#B5502F" stroke="#FCF9F3" strokeWidth="1.3" />
        <line x1="142" x2="142" y1="12" y2="104" stroke="#1F1E1D" strokeOpacity=".16" strokeDasharray="2 3" />
        <g className="forecast-axis-labels"><text x="10" y="119">M</text><text x="32" y="119">T</text><text x="54" y="119">W</text><text x="76" y="119">T</text><text x="98" y="119">F</text><text x="120" y="119">S</text><text x="142" y="119">S</text><text x="164" y="119">R</text></g>
      </svg>
      <div className="forecast-readouts"><div><small>AT RESET</small><b>82<em>%</em></b></div><div><small>HEADROOM</small><b>2.6M</b></div></div>
      <div className="forecast-windows-head"><span>5H WINDOWS</span><b>18 USED · 4 AT CAP</b></div>
      <div className="forecast-windows">{windowLevels.map((level, index) => <i className={level === 1 ? "is-capped" : ""} key={`forecast-window-${index}`}><b style={{ height: `${level * 100}%` }} /></i>)}</div>
      <div className="forecast-model"><ModelTrack compact /><span>OPUS 47 · SONNET 40 · HAIKU 13</span></div>
    </div>
  );
}

function MosaicPanel() {
  return (
    <div className="panel-content mosaic-panel">
      <div className="mosaic-head"><span>WHERE THE WEEK WENT</span><b>11.4M</b></div>
      <div className="mosaic-grid" role="img" aria-label="Proportional map of weekly project token use">
        <div className="mosaic-block mosaic-notch"><strong>NotchBox</strong><b>38%</b><small>4.33M</small></div>
        <div className="mosaic-block mosaic-dissertation"><strong>Dissertation</strong><b>27%</b><small>3.08M</small></div>
        <div className="mosaic-block mosaic-graphify"><strong>graphify</strong><b>16%</b><small>1.82M</small></div>
        <div className="mosaic-block mosaic-research"><strong>Research</strong><b>11%</b></div>
        <div className="mosaic-block mosaic-other"><strong>Other</strong><b>8%</b></div>
      </div>
      <div className="mosaic-callout"><span>TOP FOUR PROJECTS</span><b>92% <i>of the week</i></b></div>
      <div className="mosaic-splitbar">
        <div className="mosaic-splitbar-label"><span>MODEL MIX</span><span>BY TOKEN SHARE</span></div>
        <ModelTrack compact />
        <div className="mosaic-model-labels"><span>O <b>47</b></span><span>S <b>40</b></span><span>H <b>13</b></span></div>
      </div>
    </div>
  );
}

function WindowsPanel() {
  const windows = [0.56, 0.72, 0.48, 1, 0.64, 0.82, 0.45, 1, 0.7, 0.58, 0.78, 0.63, 1, 0.54, 0.86, 1, 0.66, 0.71];
  return (
    <div className="panel-content windows-panel">
      <div className="windows-head"><span>FIVE-HOUR WINDOWS</span><span className="window-alert">4 CROSSED</span></div>
      <div className="windows-count"><strong>18</strong><span><b>used this week</b><small>18 starts · 4 reached the cap</small></span></div>
      <div className="window-grid" aria-label="Eighteen five-hour windows, four at capacity">
        {windows.map((level, index) => <span className={level === 1 ? "is-crossed" : ""} key={`window-box-${index}`}><i style={{ height: `${level * 100}%` }} /></span>)}
      </div>
      <div className="window-grid-foot"><span>MON</span><i /><span>THU</span><i /><span>SUN</span></div>
      <div className="current-window">
        <div><span>CURRENT WINDOW</span><b>71%</b></div>
        <span className="current-window-track"><i style={{ width: "71%" }} /></span>
        <small>2h 14m until reset · 18:40</small>
      </div>
      <div className="windows-meta"><span>34 sessions</span><span>335k / session</span></div>
    </div>
  );
}

function CadencePanel() {
  return (
    <div className="panel-content cadence-panel">
      <div className="cadence-head"><span>DAILY PACE</span><b>AVG 1.63M</b></div>
      <div className="cadence-chart">
        {dailyTokens.map((value, index) => (
          <div className={`cadence-column${index === 3 ? " is-peak" : ""}`} key={`cadence-${index}`}>
            <small>{value.toFixed(1)}</small><i style={{ height: `${(value / 2.55) * 100}%` }} /><span>{weekdayShort[index]}</span>
          </div>
        ))}
      </div>
      <div className="cadence-peak"><span className="cadence-peak-dot" /><span><b>THU</b> is the outlier</span><strong>2.4M</strong></div>
      <div className="cadence-stats"><span>34 sessions</span><span>+12% vs W47</span></div>
    </div>
  );
}

const conversations = [
  { name: "Sync engine · design", project: "NotchBox", tokens: "1.82M", share: 16 },
  { name: "Chapter four · edits", project: "Dissertation", tokens: "1.27M", share: 11 },
  { name: "Parser refactor", project: "graphify", tokens: "0.92M", share: 8 },
  { name: "Onboarding flow", project: "NotchBox", tokens: "0.74M", share: 7 },
  { name: "Sources · synthesis", project: "Research", tokens: "0.63M", share: 6 },
];

function DocketPanel() {
  return (
    <div className="panel-content docket-panel">
      <div className="docket-head"><span>TOP CONVERSATIONS</span><b>5 OF 34</b></div>
      <div className="docket-list">
        {conversations.map((conversation, index) => (
          <div className="docket-row" key={conversation.name}>
            <span className={`docket-rank${index === 0 ? " is-first" : ""}`}>{String(index + 1).padStart(2, "0")}</span>
            <div className="docket-row-main">
              <div><strong>{conversation.name}</strong><small>{conversation.project}</small></div>
              <div className="docket-meter"><i style={{ width: `${conversation.share * 3.2}%` }} /></div>
            </div>
            <div className="docket-row-value"><b>{conversation.tokens}</b><small>{conversation.share}%</small></div>
          </div>
        ))}
      </div>
      <div className="docket-foot"><span>TOP FIVE · 48% OF WEEK</span><b>5.38M TOKENS</b></div>
    </div>
  );
}

function BottomPane({ studyId }: { studyId: number }) {
  if (studyId === 9) {
    return (
      <div className="tile-bottom bottom-models">
        <div className="bottom-intro"><span>MODEL MIX</span><b>Distinct model choices, one weekly budget.</b></div>
        <div className="bottom-model-track"><ModelTrack compact /><div className="bottom-model-legend">{modelShares.map((model) => <span key={model.name}><i className={`mix-${model.color}`} />{model.name}<b>{model.share}%</b></span>)}</div></div>
        <div className="bottom-fact"><strong>+12%</strong><span>vs last week</span><b>34 sessions</b></div>
      </div>
    );
  }
  if (studyId === 10) {
    const windows = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17];
    return (
      <div className="tile-bottom bottom-windows">
        <div className="bottom-window-head"><span>18 FIVE-HOUR WINDOWS STARTED</span><b>4 REACHED CAP</b></div>
        <div className="window-ribbon">
          {windows.map((index) => <i className={[3, 7, 12, 15].includes(index) ? "is-capped" : ""} key={`ribbon-window-${index}`} />)}
        </div>
        <div className="bottom-window-foot"><span>MON <i /> TUE <i /> WED <i /> THU <i /> FRI <i /> SAT <i /> SUN</span><b>Current 5h window · 71% · resets 18:40</b></div>
      </div>
    );
  }
  if (studyId === 11) {
    return (
      <div className="tile-bottom bottom-workmix">
        <div className="bottom-work-head"><span>PROJECT MIX</span><b>NOTCHBOX TAKES THE LARGEST SHARE</b></div>
        <div className="project-mix-bar" aria-label="NotchBox 38 percent, Dissertation 27 percent, graphify 16 percent, Research 11 percent, Other 8 percent">
          <i className="project-seg project-seg--one" style={{ width: "38%" }} /><i className="project-seg project-seg--two" style={{ width: "27%" }} /><i className="project-seg project-seg--three" style={{ width: "16%" }} /><i className="project-seg project-seg--four" style={{ width: "11%" }} /><i className="project-seg project-seg--other" style={{ width: "8%" }} />
        </div>
        <div className="project-mix-legend"><span><i className="project-seg--one" />NotchBox <b>38%</b></span><span><i className="project-seg--two" />Dissertation <b>27%</b></span><span><i className="project-seg--three" />graphify <b>16%</b></span><span><i className="project-seg--four" />Research <b>11%</b></span><span><i className="project-seg--other" />Other <b>8%</b></span></div>
        <div className="bottom-work-foot"><span>TOP FOUR · 92% OF WEEK</span><b>1.63M TOKENS / DAY</b><span>↑ 12% VS LAST WEEK</span></div>
      </div>
    );
  }
  return (
    <div className="tile-bottom bottom-docket">
      <div className="bottom-docket-title"><span>WEEK IN ONE LINE</span><b>11.4M TOKENS</b></div>
      <div className="bottom-docket-models">
        <ModelTrack compact />
        <div>{modelShares.map((model) => <span key={model.name}><i className={`mix-${model.color}`} />{model.short}<b>{model.share}%</b></span>)}</div>
      </div>
      <div className="bottom-docket-stats"><span><small>AVG / DAY</small><b>1.63M</b></span><span><small>SESSIONS</small><b>34</b></span><span><small>PEAK</small><b>THU · 15:00</b></span><span><small>AT RESET</small><b>82% · ON PACE</b></span></div>
    </div>
  );
}

function StudyCard({ study }: { study: Study }) {
  const layoutName = study.layout === "divider" ? "THIN DIVIDER" : study.layout === "column" ? "COLUMN BOX" : "COLUMN + BASE";
  const structure = (
    <>
      <RingPane studyId={study.id} />
      <WeekPane />
      <SummaryPane studyId={study.id} layout={study.layout} />
    </>
  );

  return (
    <article className={`study-card study-card--${study.layout}`}>
      <div className="study-heading">
        <span className="study-number">{String(study.id).padStart(2, "0")}</span>
        <div className="study-heading-copy"><div className="study-name-row"><h2>{study.title}</h2><span className="study-category">{study.label}</span></div><p>{study.subtitle}</p></div>
        <span className={`layout-pill layout-pill--${study.layout}`}><i />{layoutName}</span>
      </div>
      <div className={`tile tile--${study.layout}`} aria-label={`${study.title} weekly Claude usage design`}>
        {study.layout === "split" ? <><div className="tile-top">{structure}</div><BottomPane studyId={study.id} /></> : structure}
      </div>
      <div className="tile-footnote"><span>CLAUDE USAGE · ILLUSTRATIVE WEEK</span><span>23—29 NOV 2026 <i /> W48</span></div>
    </article>
  );
}

export default function DesignLab() {
  const [activeFilter, setActiveFilter] = useState<Filter>("all");
  const visibleStudies = studies.filter((study) => activeFilter === "all" || study.layout === activeFilter);

  return (
    <main className="app-shell" id="top">
      <header className="topbar">
        <a className="brand-lockup" href="#top" aria-label="NotchBox Design Lab home">
          <BrandMark />
          <span className="brand-copy"><b>notchbox</b><small>MAC COMPANION</small></span>
        </a>
        <nav className="app-nav" aria-label="NotchBox sections">
          <span className="nav-link"><NavGlyph name="home" />Home</span>
          <span className="nav-link"><NavGlyph name="folder" />Folders</span>
          <span className="nav-link"><NavGlyph name="tray" />Tray</span>
          <span className="nav-link nav-link--active"><NavGlyph name="lab" />Design Lab</span>
        </nav>
        <div className="top-week"><span className="live-indicator" /><span>W48 <i /> 23—29 NOV</span><span className="top-avatar">N</span></div>
      </header>

      <section className="hero-section" aria-labelledby="page-title">
        <div className="hero-copy">
          <div className="hero-kicker"><span>NOTCHBOX</span><i /> DESIGN LAB <i /> CLAUDE / WEEKLY USAGE</div>
          <h1 id="page-title">One week.<br /><em>Twelve ways to read it.</em></h1>
          <p>Twelve visual directions for the slim space beside your weekly view. The week stays constant; each study gives its signal a different, more considered shape.</p>
          <div className="hero-details"><span><i className="hero-spark"><SparkMark /></i> 12 independent studies</span><span>ONE SHARED DATASET</span><span>ILLUSTRATIVE DATA · NOT LIVE</span></div>
        </div>
        <aside className="hero-snapshot" aria-label="Illustrative weekly usage snapshot">
          <div className="snapshot-head"><span>THE SHARED WEEK</span><span>W48</span></div>
          <div className="snapshot-body"><div><strong>11.4</strong><em>M</em><small>tokens used</small></div><svg viewBox="0 0 70 70" aria-hidden="true"><circle cx="35" cy="35" r="27" fill="none" stroke="#E8DCCD" strokeWidth="5" /><circle cx="35" cy="35" r="27" fill="none" stroke="#D97757" strokeWidth="5" pathLength="100" strokeDasharray="78 100" transform="rotate(-90 35 35)" strokeLinecap="round" /><text x="35" y="38" textAnchor="middle">78%</text></svg></div>
          <div className="snapshot-foot"><span>14.6M WEEKLY PLAN</span><span><i /> +12% VS W47</span></div>
        </aside>
      </section>

      <section className="studies-section" id="studies" aria-labelledby="studies-title">
        <div className="section-toolbar">
          <div className="section-intro"><div className="section-kicker">THE STUDIES</div><h2 id="studies-title">Choose a way in.</h2><p>Same week, same scale. Different visual logic.</p></div>
          <div className="filter-area">
            <div className="filter-context"><span className="filter-live-dot" /> {visibleStudies.length} studies <i /> sample data held constant</div>
            <div className="filter-tabs" role="tablist" aria-label="Filter studies by layout">
              {filters.map((filter) => (
                <button type="button" key={filter.id} role="tab" aria-selected={activeFilter === filter.id} className={`filter-tab${activeFilter === filter.id ? " filter-tab--active" : ""}`} onClick={() => setActiveFilter(filter.id)}>
                  {filter.label}<span>{filter.count}</span>
                </button>
              ))}
            </div>
          </div>
        </div>

        <div className="study-grid">
          {visibleStudies.map((study) => <StudyCard key={study.id} study={study} />)}
        </div>
      </section>

      <section className="closing-note" aria-labelledby="closing-title">
        <div className="closing-intro"><div className="section-kicker">A NOTE ON THE SHAPES</div><h2 id="closing-title">Let the signal choose its shape.</h2><p>More detail only earns its place when the layout gives it room to breathe.</p></div>
        <div className="closing-picks">
          <div><span>THE EVERYDAY GLANCE</span><b>01 · Almanac</b><small>The light divider keeps the calendar in charge.</small></div>
          <div><span>PACE &amp; HEADROOM</span><b>08 · Forecast</b><small>Best when the useful question is “where will I land?”</small></div>
          <div><span>DEEPER WEEK REVIEW</span><b>12 · Docket</b><small>The lower band earns its space for ranked detail.</small></div>
        </div>
      </section>

      <footer className="page-footer"><span><BrandMark /> NOTCHBOX · DESIGN LAB</span><span>WEEK 48 · 23—29 NOV 2026 <i /> 12 STUDIES <i /> THREE LAYOUT FAMILIES</span></footer>
    </main>
  );
}
