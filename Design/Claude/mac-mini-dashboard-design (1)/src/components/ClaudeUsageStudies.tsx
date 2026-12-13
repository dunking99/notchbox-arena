"use client";

import React, { useState } from "react";
import type { WeeklyTelemetryData, StudyDefinition } from "@/lib/notchbox-seed";
import { Star, Pin, MessageSquareText, Check } from "lucide-react";

// Cubic Bezier smoothing helpers matching the attached HTML's exact curve math
function curve(pts: [number, number][]): string {
  let d = "";
  for (let i = 0; i < pts.length - 1; i++) {
    const p0 = pts[i - 1] || pts[i];
    const p1 = pts[i];
    const p2 = pts[i + 1];
    const p3 = pts[i + 2] || pts[i + 1];
    const c1x = p1[0] + (p2[0] - p0[0]) / 6;
    const c1y = p1[1] + (p2[1] - p0[1]) / 6;
    const c2x = p2[0] - (p3[0] - p1[0]) / 6;
    const c2y = p2[1] - (p3[1] - p1[1]) / 6;
    d +=
      " C " +
      c1x.toFixed(2) +
      " " +
      c1y.toFixed(2) +
      ", " +
      c2x.toFixed(2) +
      " " +
      c2y.toFixed(2) +
      ", " +
      p2[0].toFixed(2) +
      " " +
      p2[1].toFixed(2);
  }
  return d;
}

function smoothPath(pts: [number, number][]): string {
  if (pts.length === 0) return "";
  return "M " + pts[0][0].toFixed(2) + " " + pts[0][1].toFixed(2) + curve(pts);
}

export function SharedSvgDefs() {
  return (
    <svg
      width="0"
      height="0"
      style={{ position: "absolute" }}
      aria-hidden="true"
    >
      <defs>
        <pattern
          id="hatchW"
          width="7"
          height="7"
          patternUnits="userSpaceOnUse"
          patternTransform="rotate(45)"
        >
          <line
            x1="0"
            y1="0"
            x2="0"
            y2="7"
            stroke="#8A3820"
            strokeWidth="2.2"
          />
        </pattern>
        <pattern
          id="hatchS"
          width="7"
          height="7"
          patternUnits="userSpaceOnUse"
          patternTransform="rotate(45)"
        >
          <line
            x1="0"
            y1="0"
            x2="0"
            y2="7"
            stroke="#C56A47"
            strokeWidth="2.2"
          />
        </pattern>
        <pattern
          id="hatchSage"
          width="6"
          height="6"
          patternUnits="userSpaceOnUse"
          patternTransform="rotate(45)"
        >
          <line
            x1="0"
            y1="0"
            x2="0"
            y2="6"
            stroke="#7C8B5A"
            strokeWidth="1.6"
            strokeOpacity="0.45"
          />
        </pattern>
        <g id="sparkG">
          <line
            x1="0"
            y1="-30"
            x2="0"
            y2="30"
            stroke="#D97757"
            strokeWidth="8.5"
            strokeLinecap="round"
          />
          <line
            x1="-26"
            y1="-15"
            x2="26"
            y2="15"
            stroke="#D97757"
            strokeWidth="8.5"
            strokeLinecap="round"
          />
          <line
            x1="-26"
            y1="15"
            x2="26"
            y2="-15"
            stroke="#D97757"
            strokeWidth="8.5"
            strokeLinecap="round"
          />
        </g>
      </defs>
    </svg>
  );
}

interface SharedPaneProps {
  week: WeeklyTelemetryData;
  onPrevWeek?: () => void;
  onNextWeek?: () => void;
}

export function RingPane({ week }: { week: WeeklyTelemetryData }) {
  const wSolid = +(week.weeklyPct * 0.765).toFixed(2);
  const wHatch = +(week.weeklyPct - wSolid).toFixed(2);
  const hSolid = +(week.fiveHourPct * 0.9).toFixed(2);
  const hHatch = +(week.fiveHourPct - hSolid).toFixed(2);

  return (
    <div className="pane ringpane">
      <div className="ring">
        <svg className="ringsvg" viewBox="-50 -50 100 100">
          <g transform="rotate(-90)">
            <circle r="46" fill="none" stroke="#E8DCCD" strokeWidth="8" />
            <circle
              r="46"
              fill="none"
              stroke="#D97757"
              strokeWidth="8"
              pathLength={100}
              strokeDasharray={`${wSolid} 100`}
              strokeLinecap="round"
            />
            <circle
              r="46"
              fill="none"
              stroke="url(#hatchW)"
              strokeWidth="8"
              pathLength={100}
              strokeDasharray={`${wHatch} 100`}
              strokeDashoffset={-wSolid}
              strokeLinecap="round"
            />
            <circle r="38" fill="none" stroke="#E8DCCD" strokeWidth="8" />
            <circle
              r="38"
              fill="none"
              stroke="#E48F6D"
              strokeWidth="8"
              pathLength={100}
              strokeDasharray={`${hSolid} 100`}
              strokeLinecap="round"
            />
            <circle
              r="38"
              fill="none"
              stroke="url(#hatchS)"
              strokeWidth="8"
              pathLength={100}
              strokeDasharray={`${hHatch} 100`}
              strokeDashoffset={-hSolid}
              strokeLinecap="round"
            />
          </g>
        </svg>
        <div className="sparkwrap">
          <svg viewBox="-50 -50 100 100">
            <use href="#sparkG" />
          </svg>
        </div>
      </div>
      <div className="chips">
        <div className="chip h">
          <span className="hicon">
            <svg viewBox="0 0 24 24">
              <path d="M20 12a8 8 0 1 1-2.3-5.6" />
              <path d="M20 4v5h-5" />
            </svg>
          </span>
          <div className="cinfo">
            <div className="cv">{week.fiveHourPct}%</div>
            <div className="cs">{week.fiveHourReset}</div>
            <div className="cd">{week.fiveHourLeft}</div>
          </div>
        </div>
        <div className="chip w">
          <span className="hicon">
            <svg viewBox="0 0 24 24">
              <rect x="3.5" y="5" width="17" height="15" rx="2.5" />
              <path d="M3.5 10h17M8 3v4M16 3v4" />
            </svg>
          </span>
          <div className="cinfo">
            <div className="cv">{week.weeklyPct}%</div>
            <div className="cs">{week.weeklyResetDay}</div>
            <div className="cd">{week.weeklyResetDate}</div>
          </div>
        </div>
      </div>
    </div>
  );
}

export function WeekMatrixPane({
  week,
  onPrevWeek,
  onNextWeek,
  isUnifiedChild = false,
}: SharedPaneProps & { isUnifiedChild?: boolean }) {
  const days = ["M", "T", "W", "T", "F", "S", "S"];
  const dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

  return (
    <div className={isUnifiedChild ? "weekpane" : "pane weekpane"}>
      <div className="wkhead">
        <button
          type="button"
          className="wkbtn"
          aria-label="Previous week"
          onClick={onPrevWeek}
          title="Previous week snapshot"
        >
          <svg viewBox="0 0 16 16">
            <path d="M10 3 5 8l5 5" />
          </svg>
        </button>
        <div className="wkrng">
          <b>{week.dateRangeShort}</b> {week.monthLabel}{" "}
          <span>{week.weekCode}</span>
        </div>
        <button
          type="button"
          className="wkbtn"
          aria-label="Next week"
          onClick={onNextWeek}
          title="Next week snapshot"
        >
          <svg viewBox="0 0 16 16">
            <path d="m6 3 5 5-5 5" />
          </svg>
        </button>
      </div>
      <div className="mgrid">
        <div className="mhead">
          {days.map((d, i) =>
            i === 6 ? (
              <span key={i} className="sun">
                <svg viewBox="-50 -50 100 100">
                  <use href="#sparkG" />
                </svg>
              </span>
            ) : (
              <span key={i}>{d}</span>
            )
          )}
          <span />
        </div>
        {week.matrixWeeks.map((row, wi) => (
          <div className="mrow" key={wi}>
            {row.map((v, di) => {
              const o = 0.22 + (v / 100) * 0.62;
              const isNow = wi === week.matrixWeeks.length - 1 && di === 6;
              const isLt = o < 0.37;
              return (
                <div
                  key={di}
                  className={`dpill${isLt ? " lt" : ""}${isNow ? " now" : ""}`}
                  style={{
                    background: `rgba(181,80,47,${o.toFixed(2)})`,
                  }}
                  title={`${dayNames[di]} · ${v}% daily index`}
                >
                  {v}
                </div>
              );
            })}
            <div
              className="cap"
              title={`Week cumulative: ${week.matrixCaps[wi]}%`}
            >
              <i style={{ height: `${week.matrixCaps[wi]}%` }} />
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

/* ============================================================================
   GROUP I: THIN DIVIDER STUDIES (01 - 04)
   ============================================================================ */

// STUDY 01: ALMANAC
function Study01Almanac({ week }: { week: WeeklyTelemetryData }) {
  const maxDaily = Math.max(...week.dailyTokensM);
  const top3 = week.topProjects.slice(0, 3);
  const deltaSign = week.deltaPrevWeekPct >= 0 ? "▲" : "▼";

  return (
    <div className="strip d1">
      <div className="d1-head">
        <div className="d1-no">No. {week.weekNumber}</div>
        <div className="d1-date">
          {week.dateRangeShort.replace("–", "—")} {week.monthLabel.toUpperCase()}
        </div>
      </div>
      <div className="rule" />
      <div className="d1-mix">
        <div className="lbl">Model mix</div>
        <div className="d1-mixrow">
          <div className="d1-vbar">
            <i style={{ height: `${week.opusPct}%`, background: "#83331D" }} />
            <i
              style={{ height: `${week.sonnetPct}%`, background: "#B5502F" }}
            />
            <i style={{ height: `${week.haikuPct}%`, background: "#E48F6D" }} />
          </div>
          <div className="d1-mixlabels">
            <div>
              <span className="sw" style={{ background: "#83331D" }} />
              <b>Opus 5.5</b>
              <em>{week.opusPct}%</em>
            </div>
            <div>
              <span className="sw" style={{ background: "#B5502F" }} />
              <b>Sonnet 5.5</b>
              <em>{week.sonnetPct}%</em>
            </div>
            <div>
              <span className="sw" style={{ background: "#E48F6D" }} />
              <b>Haiku 4.5</b>
              <em>{week.haikuPct}%</em>
            </div>
          </div>
        </div>
      </div>
      <div className="rule" />
      <div className="d1-proj">
        <div className="lbl">Top work</div>
        {top3.map((p) => (
          <React.Fragment key={p.name}>
            <div className="d1-prow">
              <span className="nm">{p.name}</span>
              <span className="pc">{p.pct}%</span>
            </div>
            <div className="d1-pbar">
              <i style={{ width: `${p.pct}%` }} />
            </div>
          </React.Fragment>
        ))}
      </div>
      <div className="d1-rhythm">
        <div className="lbl">Rhythm</div>
        <div className="d1-rbars">
          {week.dailyTokensM.map((t, idx) => {
            const pct = Math.max(9, Math.round((t / maxDaily) * 100));
            const isPk = t === maxDaily;
            return (
              <i
                key={idx}
                className={isPk ? "pk" : undefined}
                style={{ height: `${pct}%` }}
              />
            );
          })}
        </div>
        <div className="d1-rfoot">
          <span>
            Peak {week.peakDayLabel} {week.peakHourLabel}
          </span>
          <span>{week.sessionsCount} sessions</span>
        </div>
      </div>
      <div className="d1-foot">
        <div className="d1-tot">
          <b>{week.totalTokensM.toFixed(1)}M</b>
          <span>tokens</span>
        </div>
        <div className="d1-sub">
          {week.avgDailyTokensM.toFixed(2)}M / day{" "}
          <i>
            {deltaSign} {Math.abs(week.deltaPrevWeekPct)}%
          </i>
        </div>
        <div className="d1-pace">
          Projected <b>{week.projectedResetPct}%</b> at reset ·{" "}
          {week.headroomPct}% headroom
        </div>
      </div>
    </div>
  );
}

// STUDY 02: INSTRUMENT
function Study02Instrument({ week }: { week: WeeklyTelemetryData }) {
  const totalArc = 66.667;
  const actualDash = +((week.weeklyPct / 100) * totalArc).toFixed(2);
  const projDash = +((week.projectedResetPct / 100) * totalArc).toFixed(2);

  // Compute radial window ticks
  const n = week.windowsStarted;
  const f = week.windowsActive;
  const ticks: { x1: number; y1: number; x2: number; y2: number; active: boolean }[] = [];
  for (let i = 0; i < n; i++) {
    const a = -Math.PI / 2 + (i * 2 * Math.PI) / n;
    ticks.push({
      x1: 23 + 13.5 * Math.cos(a),
      y1: 23 + 13.5 * Math.sin(a),
      x2: 23 + 17 * Math.cos(a),
      y2: 23 + 17 * Math.sin(a),
      active: i < f,
    });
  }

  // Dial bead position along 240 deg arc starting at 150 deg
  const deg = 150 + (week.weeklyPct / 100) * 240;
  const rad = (deg * Math.PI) / 180;
  const beadX = 56 + 40 * Math.cos(rad);
  const beadY = 50 + 40 * Math.sin(rad);

  return (
    <div className="strip d2">
      <div className="d2-head">
        <span className="lbl">Instrument</span>
        <span className="mono">{week.weekCode}</span>
      </div>
      <div className="d2-gauge">
        <svg viewBox="0 0 112 92">
          <g transform="rotate(150 56 50)">
            <circle
              cx="56"
              cy="50"
              r="40"
              fill="none"
              stroke="#E8DCCD"
              strokeWidth="7"
              pathLength={100}
              strokeDasharray="66.667 100"
              strokeLinecap="round"
            />
            <circle
              cx="56"
              cy="50"
              r="40"
              fill="none"
              stroke="#E48F6D"
              strokeOpacity=".45"
              strokeWidth="7"
              pathLength={100}
              strokeDasharray={`${projDash} 100`}
              strokeLinecap="round"
            />
            <circle
              cx="56"
              cy="50"
              r="40"
              fill="none"
              stroke="#B5502F"
              strokeWidth="7"
              pathLength={100}
              strokeDasharray={`${actualDash} 100`}
              strokeLinecap="round"
            />
            <circle
              cx="56"
              cy="50"
              r="47"
              fill="none"
              stroke="rgba(58,40,28,.16)"
              strokeWidth="1"
              pathLength={100}
              strokeDasharray=".35 6.05"
            />
          </g>
          <circle cx={beadX.toFixed(1)} cy={beadY.toFixed(1)} r="2.4" fill="#1F1E1D" />
        </svg>
        <div className="d2-gv">
          <b>{week.weeklyPct}</b>
          <em>%</em>
        </div>
        <div className="d2-gl">weekly limit</div>
      </div>
      <div className="d2-sub">
        <div className="d2-mini">
          <svg viewBox="0 0 46 46">
            <circle
              cx="23"
              cy="23"
              r="17"
              fill="none"
              stroke="#E8DCCD"
              strokeWidth="4.5"
            />
            <circle
              cx="23"
              cy="23"
              r="17"
              fill="none"
              stroke="#E48F6D"
              strokeWidth="4.5"
              pathLength={100}
              strokeDasharray={`${week.fiveHourPct} 100`}
              transform="rotate(-90 23 23)"
              strokeLinecap="round"
            />
            <text
              x="23"
              y="25.5"
              textAnchor="middle"
              fontSize="8"
              fontWeight="600"
              fill="#1F1E1D"
              fontFamily="Inter,sans-serif"
            >
              {week.fiveHourPct}
            </text>
          </svg>
          <span className="ml">5-hour</span>
        </div>
        <div className="d2-mini">
          <svg viewBox="0 0 46 46">
            <g>
              {ticks.map((t, i) => (
                <line
                  key={i}
                  x1={t.x1.toFixed(1)}
                  y1={t.y1.toFixed(1)}
                  x2={t.x2.toFixed(1)}
                  y2={t.y2.toFixed(1)}
                  stroke={t.active ? "#B5502F" : "#E3D5C6"}
                  strokeWidth="2.2"
                  strokeLinecap="round"
                />
              ))}
            </g>
            <text
              x="23"
              y="25.5"
              textAnchor="middle"
              fontSize="7"
              fontWeight="600"
              fill="#1F1E1D"
              fontFamily="Inter,sans-serif"
            >
              {f}/{n}
            </text>
          </svg>
          <span className="ml">windows</span>
        </div>
      </div>
      <div className="d2-bottom">
        <div className="d2-mix">
          <div className="mixbar">
            <i style={{ width: `${week.opusPct}%`, background: "#83331D" }} />
            <i style={{ width: `${week.sonnetPct}%`, background: "#B5502F" }} />
            <i style={{ width: `${week.haikuPct}%`, background: "#E48F6D" }} />
          </div>
          <div className="mixlbl">
            <span>OPUS {week.opusPct}</span>
            <span>SONNET {week.sonnetPct}</span>
            <span>HAIKU {week.haikuPct}</span>
          </div>
        </div>
        <div className="d2-foot">
          <span>SESSIONS {week.sessionsCount}</span>
          <span>PEAK {week.peakHourLabel}</span>
        </div>
        <div className="d2-foot">
          <b>ON TRACK</b>
          <span>{week.headroomPct}% HEADROOM</span>
        </div>
      </div>
    </div>
  );
}

// STUDY 03: RIVER
function Study03River({ week }: { week: WeeklyTelemetryData }) {
  const tok = week.dailyTokensM;
  const opus = [0.5, 0.44, 0.4, 0.52, 0.46, 0.38, 0.42];
  const son = [0.38, 0.44, 0.42, 0.36, 0.42, 0.46, 0.44];
  const cx = 37;
  const top = 16;
  const bot = 190;
  const mx = Math.max(...tok);
  const ys = tok.map((_, i) => top + ((bot - top) * i) / (tok.length - 1));
  const left: number[] = [];
  const b1: number[] = [];
  const b2: number[] = [];
  const right: number[] = [];

  tok.forEach((t, i) => {
    const w = Math.pow(t / mx, 0.62) * 56;
    const half = w / 2;
    left.push(cx - half);
    right.push(cx + half);
    b1.push(cx - half + w * opus[i]);
    b2.push(cx - half + w * (opus[i] + son[i]));
  });

  function band(a: number[], b: number[]) {
    const topPts: [number, number][] = a.map((x, i) => [x, ys[i]]);
    const botPts: [number, number][] = b
      .map((x, i): [number, number] => [x, ys[i]])
      .reverse();
    return (
      smoothPath(topPts) +
      " L " +
      botPts[0][0].toFixed(2) +
      " " +
      botPts[0][1].toFixed(2) +
      curve(botPts) +
      " Z"
    );
  }

  const top3 = week.topProjects.slice(0, 3);

  return (
    <div className="strip d3">
      <div className="d3-head">
        <span className="mono">{week.weekCode}</span>
        <span className="ser">the week, as flow</span>
      </div>
      <div className="d3-body">
        <div className="d3-river">
          <svg viewBox="0 0 74 210" preserveAspectRatio="xMidYMid meet">
            <defs>
              <linearGradient id="rgA" x1="0" y1="0" x2="1" y2="0">
                <stop offset="0" stopColor="#83331D" />
                <stop offset="1" stopColor="#9C4127" />
              </linearGradient>
              <linearGradient id="rgB" x1="0" y1="0" x2="1" y2="0">
                <stop offset="0" stopColor="#B5502F" />
                <stop offset="1" stopColor="#C96745" />
              </linearGradient>
              <linearGradient id="rgC" x1="0" y1="0" x2="1" y2="0">
                <stop offset="0" stopColor="#E48F6D" />
                <stop offset="1" stopColor="#EFAF94" />
              </linearGradient>
            </defs>
            <path d={band(left, b1)} fill="url(#rgA)" />
            <path d={band(b1, b2)} fill="url(#rgB)" />
            <path d={band(b2, right)} fill="url(#rgC)" />
            <circle cx="37" cy="190" r="2.2" fill="#1F1E1D" />
            <text
              x="37"
              y="204"
              textAnchor="middle"
              fontSize="4"
              fill="#A2968A"
              fontFamily="JetBrains Mono,monospace"
            >
              SUN {week.dateRangeShort.split("–")[1]}
            </text>
            <text
              x="37"
              y="11"
              textAnchor="middle"
              fontSize="4"
              fill="#A2968A"
              fontFamily="JetBrains Mono,monospace"
            >
              MON {week.dateRangeShort.split("–")[0]}
            </text>
          </svg>
        </div>
        <div className="d3-labels">
          <div className="d3-model">
            <div className="lbl">Model</div>
            <div className="mtop">
              <span className="dot" style={{ background: "#83331D" }} />
              <b>Opus 5.5</b>
              <em>{week.opusPct}%</em>
            </div>
            <div className="mtop">
              <span className="dot" style={{ background: "#B5502F" }} />
              <b>Sonnet 5.5</b>
              <em>{week.sonnetPct}%</em>
            </div>
            <div className="mtop">
              <span className="dot" style={{ background: "#E48F6D" }} />
              <b>Haiku 4.5</b>
              <em>{week.haikuPct}%</em>
            </div>
          </div>
          <div className="d3-top">
            <div className="lbl">Top</div>
            {top3.map((p) => (
              <div className="d3-trow" key={p.name}>
                <span className="tick" />
                <span className="nm">{p.name}</span>
                <span className="pc">{p.pct}%</span>
              </div>
            ))}
          </div>
        </div>
      </div>
      <div className="d3-foot">
        <span>{week.totalTokensM.toFixed(1)}M TOK</span>
        <span>{week.avgDailyTokensM.toFixed(2)}M / DAY</span>
        <span>{week.projectedResetPct}% AT RESET</span>
      </div>
    </div>
  );
}

// STUDY 04: SOLAR DIAL (Circadian 24-Hour Polar Rose Clock - Thin Divider)
function Study04SolarDial({ week }: { week: WeeklyTelemetryData }) {
  // 24 hours of radial petal intensity (00:00 to 23:00)
  const hourlyWeights = [
    0.12, 0.08, 0.05, 0.04, 0.04, 0.06, 0.14, 0.28, 0.46, 0.68, 0.78, 0.72,
    0.54, 0.76, 0.92, 1.0, 0.88, 0.74, 0.52, 0.42, 0.36, 0.28, 0.2, 0.15,
  ];
  const cx = 64;
  const cy = 64;
  const innerR = 17;
  const maxOuterR = 52;

  return (
    <div className="strip d4-solar">
      <div className="d4s-head">
        <span className="mono">SOLAR / 24H</span>
        <span className="pk">AVG PK {week.avgPeakHourLabel}</span>
      </div>

      <div className="d4s-dial">
        <svg viewBox="0 0 128 128">
          {/* Outer compass ring & 4 cardinal hour ticks */}
          <circle
            cx={cx}
            cy={cy}
            r="53"
            fill="none"
            stroke="#E8DCCD"
            strokeWidth="0.8"
            strokeDasharray="1.5 2.5"
          />
          <circle
            cx={cx}
            cy={cy}
            r="36"
            fill="none"
            stroke="#E8DCCD"
            strokeWidth="0.7"
          />
          {/* Afternoon Deep Work Sector Highlight (13:00 - 18:00) */}
          <path
            d="M 64 64 L 48.2 114.6 A 53 53 0 0 1 11 64 Z"
            fill="#D97757"
            fillOpacity="0.10"
          />

          {/* 24 Radial Hour Petals */}
          {hourlyWeights.map((w, h) => {
            const angle = -Math.PI / 2 + (h * 2 * Math.PI) / 24;
            const r2 = innerR + w * (maxOuterR - innerR);
            const x1 = cx + (innerR + 1.5) * Math.cos(angle);
            const y1 = cy + (innerR + 1.5) * Math.sin(angle);
            const x2 = cx + r2 * Math.cos(angle);
            const y2 = cy + r2 * Math.sin(angle);
            const isPeak = h === 15;
            const isHigh = w > 0.7;
            const strokeColor = isPeak
              ? "#83331D"
              : isHigh
              ? "#B5502F"
              : w > 0.35
              ? "#D97757"
              : "#E3D2C1";
            return (
              <g key={h}>
                <line
                  x1={x1.toFixed(1)}
                  y1={y1.toFixed(1)}
                  x2={x2.toFixed(1)}
                  y2={y2.toFixed(1)}
                  stroke={strokeColor}
                  strokeWidth={isPeak ? "3.4" : isHigh ? "2.6" : "2"}
                  strokeLinecap="round"
                />
                {isPeak && (
                  <circle
                    cx={x2.toFixed(1)}
                    cy={y2.toFixed(1)}
                    r="2.6"
                    fill="#1F1E1D"
                  />
                )}
              </g>
            );
          })}

          {/* Inner Model Trinity Ring */}
          <g transform={`rotate(-90 ${cx} ${cy})`}>
            <circle
              cx={cx}
              cy={cy}
              r="14.5"
              fill="#FCF9F3"
              stroke="#E8DCCD"
              strokeWidth="3.2"
            />
            <circle
              cx={cx}
              cy={cy}
              r="14.5"
              fill="none"
              stroke="#83331D"
              strokeWidth="3.2"
              pathLength={100}
              strokeDasharray={`${week.opusPct} 100`}
            />
            <circle
              cx={cx}
              cy={cy}
              r="14.5"
              fill="none"
              stroke="#B5502F"
              strokeWidth="3.2"
              pathLength={100}
              strokeDasharray={`${week.sonnetPct} 100`}
              strokeDashoffset={-week.opusPct}
            />
            <circle
              cx={cx}
              cy={cy}
              r="14.5"
              fill="none"
              stroke="#E48F6D"
              strokeWidth="3.2"
              pathLength={100}
              strokeDasharray={`${week.haikuPct} 100`}
              strokeDashoffset={-(week.opusPct + week.sonnetPct)}
            />
          </g>

          {/* Center label */}
          <text
            x={cx}
            y={cy - 1}
            textAnchor="middle"
            fontSize="5.8"
            fontWeight="700"
            fill="#1F1E1D"
            fontFamily="JetBrains Mono,monospace"
          >
            {week.peakHourLabel}
          </text>
          <text
            x={cx}
            y={cy + 5}
            textAnchor="middle"
            fontSize="3.8"
            fill="#A2968A"
            fontFamily="Inter,sans-serif"
            letterSpacing=".08em"
          >
            PEAK
          </text>

          {/* Cardinal 24h markers */}
          <text
            x={cx}
            y="7.5"
            textAnchor="middle"
            fontSize="4.5"
            fill="#A2968A"
            fontFamily="JetBrains Mono,monospace"
          >
            00h
          </text>
          <text
            x="121"
            y={cy + 1.5}
            textAnchor="middle"
            fontSize="4.5"
            fill="#A2968A"
            fontFamily="JetBrains Mono,monospace"
          >
            06
          </text>
          <text
            x={cx}
            y="124.5"
            textAnchor="middle"
            fontSize="4.5"
            fill="#A2968A"
            fontFamily="JetBrains Mono,monospace"
          >
            12h
          </text>
          <text
            x="6.5"
            y={cy + 1.5}
            textAnchor="middle"
            fontSize="4.5"
            fill="#B5502F"
            fontWeight="600"
            fontFamily="JetBrains Mono,monospace"
          >
            18
          </text>
        </svg>
      </div>

      <div className="d4s-cadence">
        <div className="d4s-crow">
          <span>Deep focus / day</span>
          <b>{week.deepFocusHoursAvg}h avg</b>
        </div>
        <div className="d4s-crow">
          <span>5h windows ({week.windowsMaxed} max)</span>
          <div className="d4s-pips">
            {Array.from({ length: 10 }).map((_, i) => (
              <i
                key={i}
                className={
                  i < week.windowsMaxed
                    ? "max"
                    : i < Math.min(9, week.windowsActive - 4)
                    ? "on"
                    : ""
                }
              />
            ))}
          </div>
        </div>
        <div className="d4s-crow">
          <span>Session intensity</span>
          <b>
            {week.sessionsCount} · {week.tokensPerSessionK}k/s
          </b>
        </div>
      </div>

      <div className="d2-mix">
        <div className="mixbar">
          <i style={{ width: `${week.opusPct}%`, background: "#83331D" }} />
          <i style={{ width: `${week.sonnetPct}%`, background: "#B5502F" }} />
          <i style={{ width: `${week.haikuPct}%`, background: "#E48F6D" }} />
        </div>
        <div className="mixlbl">
          <span>O {week.opusPct}%</span>
          <span>S {week.sonnetPct}%</span>
          <span>H {week.haikuPct}%</span>
        </div>
      </div>

      <div className="d4s-foot">
        <span>
          {week.totalTokensM.toFixed(1)}M TOK{" "}
          <b>
            {week.deltaPrevWeekPct >= 0 ? "▲" : "▼"}
            {Math.abs(week.deltaPrevWeekPct)}%
          </b>
        </span>
        <span>{week.projectedResetPct}% RESET</span>
      </div>
    </div>
  );
}

/* ============================================================================
   GROUP II: COLUMN BOX STUDIES (05 - 08)
   ============================================================================ */

// STUDY 05: CALENDAR (Day x Hour Heatmap)
function Study05Calendar({ week }: { week: WeeklyTelemetryData }) {
  const maxD = Math.max(...week.dailyTokensM);
  const dayF = week.dailyTokensM.map((t) => 0.35 + (t / maxD) * 0.9);
  const vals: number[] = [];
  for (let d = 0; d < 7; d++) {
    for (let h = 0; h < 12; h++) {
      const hour = h * 2 + 1;
      const hf = Math.exp(-Math.pow((hour - 15) / 4.6, 2));
      let v = dayF[d] * Math.max(0.12, hf);
      v *= 0.78 + 0.22 * Math.abs(Math.sin((d * 12 + h) * 1.7));
      vals.push(v);
    }
  }
  const mx = Math.max(...vals);
  function lvl(v: number) {
    const r = v / mx;
    return r > 0.78 ? 4 : r > 0.56 ? 3 : r > 0.34 ? 2 : r > 0.16 ? 1 : 0;
  }

  return (
    <div className="pane strip d5">
      <div className="d5-head">
        <span className="mono">{week.weekCode} / HOURS</span>
        <span className="peak">PEAK {week.peakHourLabel}</span>
      </div>
      <div className="d5-heat">
        <div className="d5-hours">
          <span style={{ top: 0 }}>00</span>
          <span style={{ top: "25%" }}>06</span>
          <span style={{ top: "50%" }}>12</span>
          <span style={{ top: "75%" }}>18</span>
        </div>
        <div className="d5-grid">
          <div className="d5-days">
            <span>M</span>
            <span>T</span>
            <span>W</span>
            <span>T</span>
            <span>F</span>
            <span>S</span>
            <span>S</span>
          </div>
          <div className="d5-cells">
            {vals.map((v, i) => {
              const d = Math.floor(i / 12);
              const h = i % 12;
              const isPeak = d === 3 && h === 7;
              return (
                <i
                  key={i}
                  data-l={lvl(v)}
                  className={isPeak ? "peak" : undefined}
                />
              );
            })}
          </div>
        </div>
      </div>
      <div className="d5-key">
        <span>LESS</span>
        <i className="sq" style={{ background: "#F0C9B6" }} />
        <i className="sq" style={{ background: "#E8A88C" }} />
        <i className="sq" style={{ background: "#D97757" }} />
        <i className="sq" style={{ background: "#B5502F" }} />
        <i className="sq" style={{ background: "#83331D" }} />
        <span>MORE</span>
      </div>
      <div className="d5-foot">
        <span>{week.sessionsCount} SESSIONS</span>
        <span>{week.windowsStarted} WINDOWS</span>
        <span>{week.windowsMaxed} MAXED</span>
      </div>
      <div className="d5-mix">
        <div className="mixbar">
          <i style={{ width: `${week.opusPct}%`, background: "#83331D" }} />
          <i style={{ width: `${week.sonnetPct}%`, background: "#B5502F" }} />
          <i style={{ width: `${week.haikuPct}%`, background: "#E48F6D" }} />
        </div>
        <div className="mixlbl">
          <span>OPUS {week.opusPct}</span>
          <span>SONNET {week.sonnetPct}</span>
          <span>HAIKU {week.haikuPct}</span>
        </div>
      </div>
    </div>
  );
}

// STUDY 06: CONSTELLATION
function Study06Constellation({ week }: { week: WeeklyTelemetryData }) {
  const p = week.topProjects;
  const p0 = p[0] || { name: "NotchBox", pct: 38 };
  const p1 = p[1] || { name: "Dissertation", pct: 27 };
  const p2 = p[2] || { name: "graphify", pct: 16 };
  const p3 = p[3] || { name: "Research", pct: 11 };
  const p4 = p[4] || { name: "Other", pct: 8 };

  return (
    <div className="pane strip d6">
      <div className="d6-head">
        <span className="mono">{week.weekCode}</span>
        <span className="ser">a map of the week</span>
      </div>
      <div className="d6-map">
        <svg viewBox="0 0 126 150">
          <circle
            cx="63"
            cy="74"
            r="58"
            fill="none"
            stroke="#E8DCCD"
            strokeWidth="2"
          />
          <circle
            cx="63"
            cy="74"
            r="58"
            fill="none"
            stroke="#B5502F"
            strokeWidth="2"
            pathLength={100}
            strokeDasharray={`${week.weeklyPct} 100`}
            transform="rotate(-90 63 74)"
            strokeLinecap="round"
          />
          <circle
            cx="63"
            cy="74"
            r="47"
            fill="none"
            stroke="#B5502F"
            strokeOpacity=".14"
            strokeWidth="1"
            strokeDasharray="2 4"
          />
          <g stroke="#B5502F" strokeOpacity=".2" strokeWidth=".8">
            <line x1="63" y1="74" x2="26" y2="44" />
            <line x1="63" y1="74" x2="100" y2="56" />
            <line x1="63" y1="74" x2="30" y2="116" />
            <line x1="63" y1="74" x2="98" y2="112" />
            <line x1="63" y1="74" x2="70" y2="20" />
          </g>
          <circle cx="63" cy="74" r="17" fill="#B5502F" />
          <text
            x="63"
            y="71.5"
            textAnchor="middle"
            fontSize="6.5"
            fontWeight="600"
            fill="#fff"
            fontFamily="JetBrains Mono,monospace"
          >
            {week.totalTokensM.toFixed(1)}M
          </text>
          <text
            x="63"
            y="78.5"
            textAnchor="middle"
            fontSize="3.8"
            fill="#F7D9C8"
            fontFamily="Inter,sans-serif"
            letterSpacing=".1em"
          >
            WEEK
          </text>

          <circle cx="26" cy="44" r="13" fill="#83331D" fillOpacity=".95" />
          <text
            x="26"
            y="46.5"
            textAnchor="middle"
            fontSize="5"
            fontWeight="600"
            fill="#fff"
            fontFamily="Inter,sans-serif"
          >
            {p0.pct}
          </text>
          <text
            x="26"
            y="26"
            textAnchor="middle"
            fontSize="5"
            fill="#6F665E"
            fontFamily="Inter,sans-serif"
          >
            {p0.name}
          </text>

          <circle cx="100" cy="56" r="10" fill="#83331D" fillOpacity=".82" />
          <text
            x="100"
            y="58.2"
            textAnchor="middle"
            fontSize="4.6"
            fontWeight="600"
            fill="#fff"
            fontFamily="Inter,sans-serif"
          >
            {p1.pct}
          </text>
          <text
            x="100"
            y="40"
            textAnchor="middle"
            fontSize="5"
            fill="#6F665E"
            fontFamily="Inter,sans-serif"
          >
            {p1.name}
          </text>

          <circle cx="30" cy="116" r="7.5" fill="#83331D" fillOpacity=".68" />
          <text
            x="30"
            y="117.8"
            textAnchor="middle"
            fontSize="4.2"
            fontWeight="600"
            fill="#fff"
            fontFamily="Inter,sans-serif"
          >
            {p2.pct}
          </text>
          <text
            x="30"
            y="129"
            textAnchor="middle"
            fontSize="5"
            fill="#6F665E"
            fontFamily="Inter,sans-serif"
          >
            {p2.name}
          </text>

          <circle cx="98" cy="112" r="6" fill="#83331D" fillOpacity=".54" />
          <text
            x="98"
            y="113.6"
            textAnchor="middle"
            fontSize="3.8"
            fontWeight="600"
            fill="#fff"
            fontFamily="Inter,sans-serif"
          >
            {p3.pct}
          </text>
          <text
            x="98"
            y="124"
            textAnchor="middle"
            fontSize="5"
            fill="#6F665E"
            fontFamily="Inter,sans-serif"
          >
            {p3.name}
          </text>

          <circle cx="70" cy="20" r="4.5" fill="#83331D" fillOpacity=".4" />
          <text
            x="70"
            y="12"
            textAnchor="middle"
            fontSize="4.6"
            fill="#6F665E"
            fontFamily="Inter,sans-serif"
          >
            {p4.name} {p4.pct}
          </text>
        </svg>
      </div>
      <div className="d6-legend">
        <span>
          <i className="dot" style={{ background: "#83331D" }} />O {week.opusPct}
        </span>
        <span>
          <i className="dot" style={{ background: "#B5502F" }} />S{" "}
          {week.sonnetPct}
        </span>
        <span>
          <i className="dot" style={{ background: "#E48F6D" }} />H{" "}
          {week.haikuPct}
        </span>
      </div>
      <div className="d6-foot">
        <span>
          PROJECTED <b>{week.projectedResetPct}%</b>
        </span>
        <span>{week.sessionsCount} SESSIONS</span>
      </div>
    </div>
  );
}

// STUDY 07: FORECAST
function Study07Forecast({ week }: { week: WeeklyTelemetryData }) {
  const pct = week.dailyCumPct;
  const proj = week.projectedResetPct;
  const n = 8;
  const x0 = 5;
  const x1 = 121;
  const base = 94;
  const top = 8;
  const xs: number[] = [];
  for (let i = 0; i < n; i++) {
    xs.push(x0 + ((x1 - x0) * i) / (n - 1));
  }
  const y = (p: number) => base - (p / 100) * (base - top);
  const actual: [number, number][] = pct.map((p, i) => [xs[i], y(p)]);
  const budget: [number, number][] = [];
  for (let j = 0; j < n; j++) {
    budget.push([xs[j], y((100 * j) / (n - 1))]);
  }
  const area =
    smoothPath(actual) +
    " L " +
    xs[6].toFixed(2) +
    " " +
    base +
    " L " +
    xs[0].toFixed(2) +
    " " +
    base +
    " Z";
  const head =
    "M " +
    xs[6].toFixed(2) +
    " " +
    y(pct[6]).toFixed(2) +
    " L " +
    xs[7].toFixed(2) +
    " " +
    y(proj).toFixed(2) +
    " L " +
    xs[7].toFixed(2) +
    " " +
    y(100).toFixed(2) +
    " L " +
    xs[6].toFixed(2) +
    " " +
    y((100 * 6) / (n - 1)).toFixed(2) +
    " Z";
  const labels = ["M", "T", "W", "T", "F", "S", "S", "R"];

  const row1 = week.windowBars.slice(0, 9);
  const row2 = week.windowBars.slice(9, 18);

  return (
    <div className="pane strip d7">
      <div className="d7-head">
        <span className="mono">FORECAST / {week.weekCode}</span>
        <span className="st">
          <i />
          ON TRACK
        </span>
      </div>
      <div className="d7-chart">
        <svg viewBox="0 0 126 112">
          <defs>
            <linearGradient id="areaG" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0" stopColor="#D97757" stopOpacity=".3" />
              <stop offset="1" stopColor="#D97757" stopOpacity=".02" />
            </linearGradient>
          </defs>
          <path d={head} fill="#7C8B5A" opacity=".13" />
          <path d={area} fill="url(#areaG)" />
          <path
            d={
              "M " +
              budget
                .map((p) => `${p[0].toFixed(2)} ${p[1].toFixed(2)}`)
                .join(" L ")
            }
            fill="none"
            stroke="#1F1E1D"
            strokeOpacity=".34"
            strokeWidth=".8"
            strokeDasharray="2 2.5"
          />
          <path
            d={smoothPath(actual)}
            fill="none"
            stroke="#B5502F"
            strokeWidth="1.4"
            strokeLinejoin="round"
            strokeLinecap="round"
          />
          <path
            d={`M ${xs[6].toFixed(2)} ${y(pct[6]).toFixed(2)} L ${xs[7].toFixed(
              2
            )} ${y(proj).toFixed(2)}`}
            fill="none"
            stroke="#B5502F"
            strokeOpacity=".55"
            strokeWidth="1.2"
            strokeDasharray="2 2.5"
          />
          <line
            x1={xs[6].toFixed(2)}
            x2={xs[6].toFixed(2)}
            y1="8"
            y2="94"
            stroke="#1F1E1D"
            strokeOpacity=".16"
            strokeDasharray="1 2"
          />
          <circle
            cx={xs[6].toFixed(2)}
            cy={y(pct[6]).toFixed(2)}
            r="2.2"
            fill="#B5502F"
            stroke="#FCF9F3"
            strokeWidth="1"
          />
          <g
            fontFamily="JetBrains Mono,monospace"
            fontSize="4"
            fill="#A2968A"
            textAnchor="middle"
          >
            {labels.map((l, i) => (
              <text key={i} x={xs[i].toFixed(2)} y="107">
                {l}
              </text>
            ))}
          </g>
        </svg>
      </div>
      <div className="d7-status">
        <div>
          <div className="k">Projected at reset</div>
          <div className="v">
            {week.projectedResetPct}
            <em>%</em>
          </div>
        </div>
        <div className="r">
          <div className="k">Headroom</div>
          <div className="v">{week.headroomTokensM.toFixed(1)}M</div>
        </div>
      </div>
      <div className="d7-win">
        <div className="top">
          <span>5H WINDOWS</span>
          <span>
            {week.windowsStarted} · {week.windowsMaxed} MAXED
          </span>
        </div>
        <div className="d7-winrow">
          {row1.map((val, idx) => (
            <i key={idx}>
              <b
                className={val >= 98 ? "max" : undefined}
                style={{ height: `${val}%` }}
              />
            </i>
          ))}
        </div>
        <div className="d7-winrow">
          {row2.map((val, idx) => (
            <i key={idx}>
              <b
                className={val >= 98 ? "max" : undefined}
                style={{ height: `${val}%` }}
              />
            </i>
          ))}
        </div>
      </div>
      <div className="d7-mix">
        <div className="mixbar">
          <i style={{ width: `${week.opusPct}%`, background: "#83331D" }} />
          <i style={{ width: `${week.sonnetPct}%`, background: "#B5502F" }} />
          <i style={{ width: `${week.haikuPct}%`, background: "#E48F6D" }} />
        </div>
        <div className="mixlbl">
          <span>OPUS {week.opusPct}</span>
          <span>SONNET {week.sonnetPct}</span>
          <span>HAIKU {week.haikuPct}</span>
        </div>
      </div>
    </div>
  );
}

// STUDY 08: MOSAIC (Transcript Treemap & Cache Warmth - Column Box)
function Study08Mosaic({ week }: { week: WeeklyTelemetryData }) {
  const c = week.topConversations;
  const c0 = c[0] || {
    title: "notch-strip-12",
    pct: 21,
    tokensM: 2.4,
    turns: 48,
  };
  const c1 = c[1] || {
    title: "ch4-methodology",
    pct: 17,
    tokensM: 1.9,
    turns: 39,
  };
  const c2 = c[2] || {
    title: "ast-layout-v2",
    pct: 12,
    tokensM: 1.4,
    turns: 27,
  };
  const c3 = c[3] || {
    title: "lit-matrix",
    pct: 9,
    tokensM: 1.1,
    turns: 19,
  };

  return (
    <div className="pane strip d8-mosaic">
      <div className="d8m-head">
        <span className="mono">TRANSCRIPTS / {week.weekCode}</span>
        <span className="path">~/notchbox</span>
      </div>

      {/* Marimekko / Mosaic Treemap of Top 4 Conversations */}
      <div className="d8m-treemap">
        <div
          className="d8m-cell"
          style={{
            background: "linear-gradient(145deg, #83331D 0%, #9A3E24 100%)",
          }}
        >
          <div className="cnm">{c0.title}</div>
          <div className="cmeta">
            <span className="cpct">{c0.pct}%</span>
            <span className="ctok">
              {c0.tokensM}M · {c0.turns}t
            </span>
          </div>
        </div>
        <div
          className="d8m-cell"
          style={{
            background: "linear-gradient(145deg, #B5502F 0%, #C6613F 100%)",
          }}
        >
          <div className="cnm">{c1.title}</div>
          <div className="cmeta">
            <span className="cpct">{c1.pct}%</span>
            <span className="ctok">
              {c1.tokensM}M · {c1.turns}t
            </span>
          </div>
        </div>
        <div
          className="d8m-cell"
          style={{
            background: "linear-gradient(145deg, #D97757 0%, #E18667 100%)",
          }}
        >
          <div className="cnm">{c2.title}</div>
          <div className="cmeta">
            <span className="cpct">{c2.pct}%</span>
            <span className="ctok">
              {c2.tokensM}M · {c2.turns}t
            </span>
          </div>
        </div>
        <div
          className="d8m-cell light"
          style={{
            background: "#E6D7C6",
            border: "1px solid rgba(58,40,28,.12)",
          }}
        >
          <div className="cnm">{c3.title}</div>
          <div className="cmeta">
            <span className="cpct">{c3.pct}%</span>
            <span className="ctok">
              {c3.tokensM}M · {c3.turns}t
            </span>
          </div>
        </div>
      </div>

      {/* Transcript Telemetry Visual Bars (Cache Warmth & Thinking Effort) */}
      <div className="d8m-gauges">
        <div className="d8m-gitem">
          <div className="d8m-grow">
            <span>PROMPT CACHE WARMTH</span>
            <b style={{ color: "#7C8B5A" }}>{week.cacheHitPct}% HIT</b>
          </div>
          <div className="d8m-gbar">
            <i
              style={{
                width: `${week.cacheHitPct}%`,
                background: "#7C8B5A",
                display: "block",
              }}
            />
            <i
              style={{
                width: `${100 - week.cacheHitPct}%`,
                background: "#D97757",
                opacity: 0.45,
                display: "block",
              }}
            />
          </div>
        </div>

        <div className="d8m-gitem">
          <div className="d8m-grow">
            <span>EXTENDED THINKING</span>
            <b>{week.thinkingTokensPct}% EFFORT</b>
          </div>
          <div className="d8m-gbar">
            <i
              style={{
                width: `${week.thinkingTokensPct}%`,
                background: "#83331D",
                display: "block",
              }}
            />
            <i
              style={{
                width: `${100 - week.thinkingTokensPct}%`,
                background: "#E48F6D",
                display: "block",
              }}
            />
          </div>
        </div>
      </div>

      <div className="d2-mix" style={{ marginTop: "auto" }}>
        <div className="mixbar">
          <i style={{ width: `${week.opusPct}%`, background: "#83331D" }} />
          <i style={{ width: `${week.sonnetPct}%`, background: "#B5502F" }} />
          <i style={{ width: `${week.haikuPct}%`, background: "#E48F6D" }} />
        </div>
        <div className="mixlbl">
          <span>OPUS {week.opusPct}</span>
          <span>SONNET {week.sonnetPct}</span>
          <span>HAIKU {week.haikuPct}</span>
        </div>
      </div>

      <div className="d8m-foot">
        <span>{week.filesTouched} FILES EDITED</span>
        <span>{week.sessionsCount} SESSIONS</span>
      </div>
    </div>
  );
}

/* ============================================================================
   GROUP III: COLUMN BOX + HORIZONTAL BOX AT BOTTOM (09 - 12)
   ============================================================================ */

// STUDY 09: BLUEPRINT (Column Spec + Bottom 18-Window Timeline Waveform)
function Study09Blueprint({ week }: { week: WeeklyTelemetryData }) {
  const usedRatio = week.weeklyPct / 100;
  const oW = +(week.opusPct * usedRatio).toFixed(1);
  const sW = +(week.sonnetPct * usedRatio).toFixed(1);
  const hW = +(week.haikuPct * usedRatio).toFixed(1);
  const headW = +(100 - (oW + sW + hW)).toFixed(1);

  return (
    <>
      {/* Shorter Column Box (208px tall) */}
      <div className="pane strip d9-col">
        <div className="d8-head">
          <span className="mono">SPEC · {week.weekCode}</span>
          <span className="reg">
            <i />
            <i />
          </span>
        </div>
        <div className="d8-diagram">
          <div className="d8-call" style={{ left: `${oW / 2}%` }}>
            {week.opusPct}
          </div>
          <div className="d8-call" style={{ left: `${oW + sW / 2}%` }}>
            {week.sonnetPct}
          </div>
          <div className="d8-call" style={{ left: `${oW + sW + hW / 2}%` }}>
            {week.haikuPct}
          </div>
          <div className="d8-call" style={{ left: `${100 - headW / 2}%` }}>
            {Math.round(headW)}
          </div>
          <div className="d8-bar">
            <i style={{ width: `${oW}%`, background: "#83331D" }} />
            <i style={{ width: `${sW}%`, background: "#B5502F" }} />
            <i style={{ width: `${hW}%`, background: "#E48F6D" }} />
            <i className="hatch" style={{ width: `${headW}%` }} />
          </div>
          <div className="d8-dim">
            <span>0</span>
            <span>
              {week.totalTokensM.toFixed(1)}M / {week.limitTokensM.toFixed(1)}M
            </span>
            <span>100%</span>
          </div>
        </div>
        <div className="d8-legend">
          <span className="d8-leg">
            <i style={{ background: "#83331D" }} />
            OPUS
          </span>
          <span className="d8-leg">
            <i style={{ background: "#B5502F" }} />
            SONNET
          </span>
          <span className="d8-leg">
            <i style={{ background: "#E48F6D" }} />
            HAIKU
          </span>
          <span className="d8-leg">
            <i
              className="hatch"
              style={{
                background:
                  "repeating-linear-gradient(45deg,rgba(181,80,47,.3) 0 1px,rgba(181,80,47,.08) 1px 3px)",
              }}
            />
            BUFFER
          </span>
        </div>
        <div className="d8-table">
          <div className="d8-row">
            <span className="k">Avg / day</span>
            <span className="v">
              {week.avgDailyTokensM.toFixed(2)}M (
              {week.deltaPrevWeekPct >= 0 ? "+" : ""}
              {week.deltaPrevWeekPct}%)
            </span>
          </div>
          <div className="d8-row">
            <span className="k">Sessions</span>
            <span className="v">
              {week.sessionsCount} · {week.tokensPerSessionK}k/s
            </span>
          </div>
          <div className="d8-row">
            <span className="k">Projected</span>
            <span className="v">{week.projectedResetPct}% at reset</span>
          </div>
        </div>
      </div>

      {/* Horizontal Box at Bottom (408 x 66px) */}
      <div className="pane botbox d9-bot">
        <div className="flex items-center justify-between">
          <span
            style={{
              font: "600 5.8px/1 var(--mono)",
              letterSpacing: ".1em",
              color: "var(--clay-deep)",
            }}
          >
            5-HOUR WINDOW WAVEFORM · {week.windowsStarted} STARTED ·{" "}
            {week.windowsMaxed} CROSSED 100%
          </span>
          <span
            style={{
              font: "500 5.5px/1 var(--mono)",
              letterSpacing: ".06em",
              color: "var(--faint)",
            }}
          >
            PEAK {week.peakDayLabel.toUpperCase()} {week.peakHourLabel} · REV A
          </span>
        </div>

        <div className="flex items-center gap-3 my-auto">
          {/* 18-Window Caliper Impulse Strip */}
          <div className="flex-1 flex items-end gap-[3.5px] h-[28px] pt-1">
            {week.windowBars.map((val, idx) => {
              const isMax = val >= 98;
              return (
                <div
                  key={idx}
                  className="flex-1 h-full flex flex-col justify-end items-center relative"
                  title={`Window #${idx + 1}: ${val}% used`}
                >
                  {isMax && (
                    <span
                      style={{
                        width: 4,
                        height: 4,
                        borderRadius: "50%",
                        background: "#83331D",
                        marginBottom: 1.5,
                        flexShrink: 0,
                      }}
                    />
                  )}
                  <div
                    style={{
                      width: "100%",
                      height: `${Math.max(18, val * 0.78)}%`,
                      borderRadius: "2px",
                      background: isMax
                        ? "#83331D"
                        : val > 75
                        ? "#B5502F"
                        : val > 50
                        ? "#D97757"
                        : "#E2C3B0",
                    }}
                  />
                </div>
              );
            })}
          </div>

          {/* Right schematic summary badge */}
          <div
            style={{
              borderLeft: "1px solid var(--line)",
              paddingLeft: "10px",
              display: "flex",
              flexDirection: "column",
              justifyContent: "center",
              gap: "2px",
              minWidth: "92px",
            }}
          >
            <div
              style={{
                font: "600 11px/1 var(--serif)",
                color: "var(--ink)",
              }}
            >
              {week.windowsActive}/{week.windowsStarted}{" "}
              <span
                style={{
                  font: "500 5.5px/1 var(--mono)",
                  color: "var(--faint)",
                }}
              >
                ACTIVE
              </span>
            </div>
            <div
              style={{
                font: "500 5.6px/1 var(--mono)",
                color: "var(--sage)",
              }}
            >
              +{week.headroomTokensM.toFixed(1)}M HEADROOM
            </div>
          </div>
        </div>

        <div
          className="flex justify-between"
          style={{
            font: "500 4.8px/1 var(--mono)",
            color: "var(--faint)",
            letterSpacing: ".08em",
          }}
        >
          <span>MON 00:00</span>
          <span>TUE</span>
          <span>WED</span>
          <span>THU (PEAK)</span>
          <span>FRI</span>
          <span>SAT</span>
          <span>SUN 23:59</span>
        </div>
      </div>
    </>
  );
}

// STUDY 10: LOOM (Column Alluvial Model->Project Weave + Bottom 7-Day Token Velocity)
function Study10Loom({ week }: { week: WeeklyTelemetryData }) {
  const maxDay = Math.max(...week.dailyTokensM);
  const days = ["M", "T", "W", "T", "F", "S", "S"];
  const p = week.topProjects;

  return (
    <>
      {/* Column Box: Alluvial Silk Weave connecting Models (left) to Projects (right) */}
      <div className="pane strip d10-col">
        <div className="d3-head">
          <span className="mono">LOOM / {week.weekCode}</span>
          <span className="ser">model → project</span>
        </div>

        <div className="relative flex-1 flex items-center justify-center my-0.5">
          <svg viewBox="0 0 136 146" className="w-full h-full block">
            {/* Left Model Nodes */}
            <rect x="2" y="8" width="5" height="58" rx="2" fill="#83331D" />
            <rect x="2" y="70" width="5" height="48" rx="2" fill="#B5502F" />
            <rect x="2" y="122" width="5" height="18" rx="2" fill="#E48F6D" />

            {/* Right Project Nodes */}
            <rect x="129" y="6" width="5" height="46" rx="2" fill="#83331D" />
            <rect x="129" y="56" width="5" height="34" rx="2" fill="#9E4225" />
            <rect x="129" y="94" width="5" height="24" rx="2" fill="#B5502F" />
            <rect x="129" y="122" width="5" height="18" rx="2" fill="#D97757" />

            {/* Alluvial Bezier Silk Ribbons */}
            {/* Opus -> NotchBox */}
            <path
              d="M 7 10 C 58 10, 78 8, 129 8 L 129 36 C 78 36, 58 38, 7 38 Z"
              fill="#83331D"
              fillOpacity="0.28"
            />
            {/* Opus -> Dissertation */}
            <path
              d="M 7 40 C 58 40, 78 58, 129 58 L 129 82 C 78 82, 58 64, 7 64 Z"
              fill="#83331D"
              fillOpacity="0.22"
            />
            {/* Sonnet -> NotchBox */}
            <path
              d="M 7 72 C 58 72, 78 37, 129 37 L 129 50 C 78 50, 58 84, 7 84 Z"
              fill="#B5502F"
              fillOpacity="0.25"
            />
            {/* Sonnet -> graphify */}
            <path
              d="M 7 86 C 58 86, 78 95, 129 95 L 129 114 C 78 114, 58 105, 7 105 Z"
              fill="#B5502F"
              fillOpacity="0.28"
            />
            {/* Sonnet -> Research */}
            <path
              d="M 7 106 C 58 106, 78 123, 129 123 L 129 133 C 78 133, 58 116, 7 116 Z"
              fill="#B5502F"
              fillOpacity="0.20"
            />
            {/* Haiku -> graphify & Research */}
            <path
              d="M 7 124 C 58 124, 78 114, 129 114 L 129 139 C 78 139, 58 139, 7 139 Z"
              fill="#E48F6D"
              fillOpacity="0.34"
            />

            {/* Left Labels (Models) */}
            <text
              x="11"
              y="22"
              fontSize="5.4"
              fontWeight="600"
              fill="#1F1E1D"
              fontFamily="Inter,sans-serif"
            >
              Opus 5.5
            </text>
            <text
              x="11"
              y="30"
              fontSize="5"
              fill="#6F665E"
              fontFamily="JetBrains Mono,monospace"
            >
              {week.opusPct}%
            </text>

            <text
              x="11"
              y="84"
              fontSize="5.4"
              fontWeight="600"
              fill="#1F1E1D"
              fontFamily="Inter,sans-serif"
            >
              Sonnet 5.5
            </text>
            <text
              x="11"
              y="92"
              fontSize="5"
              fill="#6F665E"
              fontFamily="JetBrains Mono,monospace"
            >
              {week.sonnetPct}%
            </text>

            <text
              x="11"
              y="130"
              fontSize="5.2"
              fontWeight="600"
              fill="#1F1E1D"
              fontFamily="Inter,sans-serif"
            >
              Haiku
            </text>
            <text
              x="11"
              y="137"
              fontSize="4.8"
              fill="#6F665E"
              fontFamily="JetBrains Mono,monospace"
            >
              {week.haikuPct}%
            </text>

            {/* Right Labels (Projects) */}
            <text
              x="125"
              y="22"
              textAnchor="end"
              fontSize="5.4"
              fontWeight="600"
              fill="#1F1E1D"
              fontFamily="Inter,sans-serif"
            >
              {p[0]?.name}
            </text>
            <text
              x="125"
              y="30"
              textAnchor="end"
              fontSize="4.8"
              fill="#6F665E"
              fontFamily="JetBrains Mono,monospace"
            >
              {p[0]?.pct}% · {p[0]?.tokensM}M
            </text>

            <text
              x="125"
              y="69"
              textAnchor="end"
              fontSize="5.4"
              fontWeight="600"
              fill="#1F1E1D"
              fontFamily="Inter,sans-serif"
            >
              {p[1]?.name}
            </text>
            <text
              x="125"
              y="77"
              textAnchor="end"
              fontSize="4.8"
              fill="#6F665E"
              fontFamily="JetBrains Mono,monospace"
            >
              {p[1]?.pct}% · {p[1]?.tokensM}M
            </text>

            <text
              x="125"
              y="104"
              textAnchor="end"
              fontSize="5.2"
              fontWeight="600"
              fill="#1F1E1D"
              fontFamily="Inter,sans-serif"
            >
              {p[2]?.name}
            </text>
            <text
              x="125"
              y="111"
              textAnchor="end"
              fontSize="4.6"
              fill="#6F665E"
              fontFamily="JetBrains Mono,monospace"
            >
              {p[2]?.pct}% · {p[2]?.tokensM}M
            </text>

            <text
              x="125"
              y="130"
              textAnchor="end"
              fontSize="5"
              fontWeight="600"
              fill="#1F1E1D"
              fontFamily="Inter,sans-serif"
            >
              {p[3]?.name}
            </text>
            <text
              x="125"
              y="137"
              textAnchor="end"
              fontSize="4.5"
              fill="#6F665E"
              fontFamily="JetBrains Mono,monospace"
            >
              {p[3]?.pct}%
            </text>
          </svg>
        </div>

        <div className="d3-foot">
          <span>{week.sessionsCount} SESSIONS</span>
          <span>PEAK {week.peakHourLabel}</span>
        </div>
      </div>

      {/* Bottom Horizontal Box: 7-Day Daily Token Velocity & Weekly Delta Strip */}
      <div className="pane botbox">
        <div className="flex items-center justify-between">
          <span className="lbl">Daily Token Velocity (M–S)</span>
          <span
            style={{
              font: "600 5.6px/1 var(--mono)",
              color: "var(--sage)",
              letterSpacing: ".06em",
            }}
          >
            {week.deltaPrevWeekPct >= 0 ? "▲" : "▼"}{" "}
            {Math.abs(week.deltaPrevWeekPct)}% VS PREV WEEK
          </span>
        </div>

        <div className="flex items-center gap-2.5 my-auto">
          {/* 7 Daily Proportional Capsules */}
          <div className="flex-1 grid grid-cols-7 gap-1.5">
            {week.dailyTokensM.map((tok, i) => {
              const fillPct = Math.max(16, Math.round((tok / maxDay) * 100));
              const isPeak = tok === maxDay;
              return (
                <div
                  key={i}
                  className="flex flex-col gap-1"
                  title={`${days[i]}: ${tok.toFixed(1)}M tokens`}
                >
                  <div className="flex items-baseline justify-between">
                    <span
                      style={{
                        font: "600 5.4px/1 var(--sans)",
                        color: isPeak ? "var(--clay-deep)" : "var(--faint)",
                      }}
                    >
                      {days[i]}
                    </span>
                    <span
                      style={{
                        font: "600 5.6px/1 var(--mono)",
                        color: isPeak ? "var(--ink)" : "var(--muted)",
                      }}
                    >
                      {tok.toFixed(1)}M
                    </span>
                  </div>
                  <div
                    style={{
                      height: "7px",
                      borderRadius: "3.5px",
                      background: "var(--track)",
                      overflow: "hidden",
                    }}
                  >
                    <div
                      style={{
                        width: `${fillPct}%`,
                        height: "100%",
                        borderRadius: "3.5px",
                        background: isPeak
                          ? "var(--clay-dark)"
                          : "var(--clay-deep)",
                      }}
                    />
                  </div>
                </div>
              );
            })}
          </div>

          {/* Right Total Callout */}
          <div
            style={{
              borderLeft: "1px solid var(--line)",
              paddingLeft: "10px",
              minWidth: "98px",
            }}
          >
            <div className="flex items-baseline gap-1">
              <b
                style={{
                  font: "600 13px/1 var(--serif)",
                  color: "var(--ink)",
                }}
              >
                {week.totalTokensM.toFixed(1)}M
              </b>
              <span
                style={{
                  font: "500 5.5px/1 var(--mono)",
                  color: "var(--faint)",
                }}
              >
                TOK
              </span>
            </div>
            <div
              style={{
                font: "500 5.6px/1.2 var(--mono)",
                color: "var(--muted)",
                marginTop: "2px",
              }}
            >
              {week.avgDailyTokensM.toFixed(2)}M / DAY AVG
            </div>
          </div>
        </div>
      </div>
    </>
  );
}

// STUDY 11: SEISMOGRAPH (Column 7-Day Joyplot Ridges + Bottom Top 4 Conversations Dock)
function Study11Seismograph({ week }: { week: WeeklyTelemetryData }) {
  const days = ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"];
  const maxD = Math.max(...week.dailyTokensM);

  return (
    <>
      {/* Column Box: 7-Day Joyplot Ridgeline Waveforms */}
      <div className="pane strip d11-col">
        <div className="d5-head">
          <span className="mono">CADENCE / 24H</span>
          <span className="peak">PK {week.peakHourLabel}</span>
        </div>

        <div className="flex-1 flex items-center justify-center">
          <svg viewBox="0 0 136 144" className="w-full h-full block">
            {/* Vertical 15:00 Peak Guideline */}
            <line
              x1="92"
              y1="6"
              x2="92"
              y2="132"
              stroke="#B5502F"
              strokeOpacity="0.28"
              strokeWidth="0.8"
              strokeDasharray="1.5 2"
            />
            {week.dailyTokensM.map((tok, dIdx) => {
              const baseY = 22 + dIdx * 17.5;
              const amp = (tok / maxD) * 16.5;
              const isThu = tok === maxD;
              const pts: [number, number][] = [
                [24, baseY],
                [40, baseY - amp * 0.15],
                [56, baseY - amp * 0.48],
                [72, baseY - amp * 0.35],
                [92, baseY - amp],
                [108, baseY - amp * 0.45],
                [128, baseY],
              ];
              const lineD = smoothPath(pts);
              const areaD = `${lineD} L 128 ${baseY} L 24 ${baseY} Z`;
              return (
                <g key={dIdx}>
                  <text
                    x="2"
                    y={baseY - 1}
                    fontSize="4.6"
                    fontWeight={isThu ? "700" : "500"}
                    fill={isThu ? "#83331D" : "#A2968A"}
                    fontFamily="JetBrains Mono,monospace"
                  >
                    {days[dIdx]}
                  </text>
                  <path
                    d={areaD}
                    fill={isThu ? "#83331D" : "#D97757"}
                    fillOpacity={isThu ? "0.32" : "0.18"}
                  />
                  <path
                    d={lineD}
                    fill="none"
                    stroke={isThu ? "#83331D" : "#B5502F"}
                    strokeWidth={isThu ? "1.5" : "1"}
                    strokeLinecap="round"
                  />
                  {isThu && (
                    <circle
                      cx="92"
                      cy={(baseY - amp).toFixed(1)}
                      r="1.8"
                      fill="#83331D"
                    />
                  )}
                </g>
              );
            })}
            <text
              x="26"
              y="141"
              fontSize="4.2"
              fill="#A2968A"
              fontFamily="JetBrains Mono,monospace"
            >
              00h
            </text>
            <text
              x="62"
              y="141"
              fontSize="4.2"
              fill="#A2968A"
              fontFamily="JetBrains Mono,monospace"
            >
              09h
            </text>
            <text
              x="92"
              y="141"
              textAnchor="middle"
              fontSize="4.4"
              fontWeight="600"
              fill="#B5502F"
              fontFamily="JetBrains Mono,monospace"
            >
              15h
            </text>
            <text
              x="124"
              y="141"
              textAnchor="end"
              fontSize="4.2"
              fill="#A2968A"
              fontFamily="JetBrains Mono,monospace"
            >
              23h
            </text>
          </svg>
        </div>

        <div className="d2-mix">
          <div className="mixbar">
            <i style={{ width: `${week.opusPct}%`, background: "#83331D" }} />
            <i style={{ width: `${week.sonnetPct}%`, background: "#B5502F" }} />
            <i style={{ width: `${week.haikuPct}%`, background: "#E48F6D" }} />
          </div>
          <div className="mixlbl">
            <span>OPUS {week.opusPct}</span>
            <span>SONNET {week.sonnetPct}</span>
            <span>HAIKU {week.haikuPct}</span>
          </div>
        </div>
      </div>

      {/* Bottom Horizontal Box: Top 4 Conversations Visual Pill Dock */}
      <div className="pane botbox">
        <div className="flex items-center justify-between">
          <span className="lbl">
            Top Conversations ({week.topConversations.reduce((a, b) => a + b.pct, 0)}% of week · {week.sessionsCount} sessions)
          </span>
          <span
            style={{
              font: "500 5.4px/1 var(--mono)",
              color: "var(--faint)",
            }}
          >
            AVG {week.tokensPerSessionK}K TOK / SESS
          </span>
        </div>

        <div className="grid grid-cols-4 gap-2 my-auto">
          {week.topConversations.slice(0, 4).map((conv, idx) => (
            <div
              key={conv.id}
              style={{
                background: "rgba(255,255,255,0.58)",
                border: "1px solid rgba(58,40,28,0.09)",
                borderRadius: "8px",
                padding: "4px 6px",
                display: "flex",
                flexDirection: "column",
                gap: "2.5px",
              }}
            >
              <div className="flex items-center justify-between gap-1">
                <span
                  style={{
                    font: "600 5.8px/1 var(--mono)",
                    color: "var(--ink)",
                    whiteSpace: "nowrap",
                    overflow: "hidden",
                    textOverflow: "ellipsis",
                  }}
                >
                  {conv.title}
                </span>
                <span
                  style={{
                    font: "700 6px/1 var(--mono)",
                    color: idx === 0 ? "#83331D" : "#B5502F",
                  }}
                >
                  {conv.pct}%
                </span>
              </div>
              <div
                style={{
                  height: "3px",
                  borderRadius: "1.5px",
                  background: "var(--track)",
                  overflow: "hidden",
                }}
              >
                <div
                  style={{
                    width: `${Math.min(100, conv.pct * 3.8)}%`,
                    height: "100%",
                    background: idx === 0 ? "#83331D" : "#B5502F",
                  }}
                />
              </div>
              <div
                className="flex justify-between"
                style={{
                  font: "500 5px/1 var(--mono)",
                  color: "var(--muted)",
                }}
              >
                <span>{conv.tokensM.toFixed(1)}M</span>
                <span>{conv.turns} turns</span>
              </div>
            </div>
          ))}
        </div>
      </div>
    </>
  );
}

// STUDY 12: QUOTIENT (Column Concentric Trinity Rings + Bottom Pace & Reset Runway)
function Study12Quotient({ week }: { week: WeeklyTelemetryData }) {
  return (
    <>
      {/* Column Box: Concentric Trinity Rings (Model Mix, Thinking Effort, Cache Hit) */}
      <div className="pane strip d12-col">
        <div className="d2-head">
          <span className="lbl">Quotient</span>
          <span className="mono">{week.weekCode}</span>
        </div>

        <div className="flex items-center justify-center my-auto">
          <svg viewBox="0 0 112 112" className="w-[110px] h-[110px] block">
            <g transform="rotate(-90 56 56)">
              {/* Outer Ring: Model Mix (Opus / Sonnet / Haiku) */}
              <circle
                cx="56"
                cy="56"
                r="46"
                fill="none"
                stroke="#E8DCCD"
                strokeWidth="7"
              />
              <circle
                cx="56"
                cy="56"
                r="46"
                fill="none"
                stroke="#83331D"
                strokeWidth="7"
                pathLength={100}
                strokeDasharray={`${week.opusPct} 100`}
                strokeLinecap="round"
              />
              <circle
                cx="56"
                cy="56"
                r="46"
                fill="none"
                stroke="#B5502F"
                strokeWidth="7"
                pathLength={100}
                strokeDasharray={`${week.sonnetPct} 100`}
                strokeDashoffset={-week.opusPct}
              />
              <circle
                cx="56"
                cy="56"
                r="46"
                fill="none"
                stroke="#E48F6D"
                strokeWidth="7"
                pathLength={100}
                strokeDasharray={`${week.haikuPct} 100`}
                strokeDashoffset={-(week.opusPct + week.sonnetPct)}
              />

              {/* Middle Ring: Extended Thinking Ratio */}
              <circle
                cx="56"
                cy="56"
                r="35.5"
                fill="none"
                stroke="#E8DCCD"
                strokeWidth="6.5"
              />
              <circle
                cx="56"
                cy="56"
                r="35.5"
                fill="none"
                stroke="#D97757"
                strokeWidth="6.5"
                pathLength={100}
                strokeDasharray={`${week.thinkingTokensPct} 100`}
                strokeLinecap="round"
              />

              {/* Inner Ring: Context Cache Hit Ratio */}
              <circle
                cx="56"
                cy="56"
                r="25.5"
                fill="none"
                stroke="#E8DCCD"
                strokeWidth="6"
              />
              <circle
                cx="56"
                cy="56"
                r="25.5"
                fill="none"
                stroke="#7C8B5A"
                strokeWidth="6"
                pathLength={100}
                strokeDasharray={`${week.cacheHitPct} 100`}
                strokeLinecap="round"
              />
            </g>

            {/* Center Readout */}
            <text
              x="56"
              y="54.5"
              textAnchor="middle"
              fontSize="9"
              fontWeight="600"
              fill="#1F1E1D"
              fontFamily="Newsreader,serif"
            >
              {week.filesTouched}
            </text>
            <text
              x="56"
              y="62"
              textAnchor="middle"
              fontSize="4.2"
              fill="#6F665E"
              fontFamily="JetBrains Mono,monospace"
              letterSpacing=".06em"
            >
              FILES
            </text>
          </svg>
        </div>

        <div className="flex flex-col gap-1 border-t border-[var(--line)] pt-1.5">
          <div className="flex justify-between text-[5.4px] font-mono text-[var(--muted)]">
            <span>
              <b style={{ color: "#83331D" }}>●</b> MIX {week.opusPct}/
              {week.sonnetPct}/{week.haikuPct}
            </span>
            <span>
              <b style={{ color: "#D97757" }}>●</b> THINK{" "}
              {week.thinkingTokensPct}%
            </span>
          </div>
          <div className="flex justify-between text-[5.4px] font-mono text-[var(--muted)]">
            <span>
              <b style={{ color: "#7C8B5A" }}>●</b> CACHE {week.cacheHitPct}%
            </span>
            <span>{week.sessionsCount} SESS</span>
          </div>
        </div>
      </div>

      {/* Bottom Horizontal Box: Full-Width Pace & Reset Runway Gauge */}
      <div className="pane botbox">
        <div className="flex items-center justify-between">
          <span className="lbl">
            Weekly Quota Runway · {week.totalTokensM.toFixed(1)}M of{" "}
            {week.limitTokensM.toFixed(1)}M Limit
          </span>
          <span
            style={{
              font: "600 5.6px/1 var(--mono)",
              color: "var(--sage)",
              letterSpacing: ".08em",
            }}
          >
            ● SAFE PACE · {week.headroomPct}% HEADROOM (
            {week.headroomTokensM.toFixed(1)}M)
          </span>
        </div>

        {/* Horizontal Runway Bar */}
        <div className="relative my-auto pt-2 pb-1">
          <div
            style={{
              height: "13px",
              borderRadius: "5px",
              background: "var(--track)",
              display: "flex",
              overflow: "hidden",
              border: "1px solid rgba(58,40,28,0.08)",
            }}
          >
            {/* Actual Used */}
            <div
              style={{
                width: `${week.weeklyPct}%`,
                background:
                  "linear-gradient(90deg, #83331D 0%, #B5502F 62%, #D97757 100%)",
              }}
            />
            {/* Projected Delta to Reset */}
            <div
              style={{
                width: `${Math.max(
                  0,
                  week.projectedResetPct - week.weeklyPct
                )}%`,
                background:
                  "repeating-linear-gradient(45deg, #B5502F 0 2px, rgba(181,80,47,0.2) 2px 4px)",
              }}
            />
            {/* Safe Headroom Buffer */}
            <div
              style={{
                width: `${week.headroomPct}%`,
                background: "rgba(124, 139, 90, 0.22)",
              }}
            />
          </div>
        </div>

        <div
          className="flex items-center justify-between"
          style={{
            font: "500 5.4px/1 var(--mono)",
            color: "var(--muted)",
          }}
        >
          <span>0% · MON 09:00</span>
          <span>
            NOW <b style={{ color: "var(--ink)" }}>{week.weeklyPct}%</b> (
            {week.avgDailyTokensM.toFixed(2)}M/D)
          </span>
          <span>
            PROJ RESET{" "}
            <b style={{ color: "var(--clay-deep)" }}>
              {week.projectedResetPct}%
            </b>
          </span>
          <span style={{ color: "var(--sage)", fontWeight: 600 }}>
            100% CEILING ({week.weeklyResetDay.toUpperCase()})
          </span>
        </div>
      </div>
    </>
  );
}

/* ============================================================================
   SINGLE STUDY TILE WRAPPER (Renders any of Studies 01 - 12)
   ============================================================================ */

interface StudyCardProps {
  study: StudyDefinition;
  week: WeeklyTelemetryData;
  onPrevWeek?: () => void;
  onNextWeek?: () => void;
  onToggleStar?: (studyNumber: number) => void;
  onPinToHome?: (studyNumber: number) => void;
  onSaveNotes?: (studyNumber: number, notes: string) => void;
  hideHeader?: boolean;
}

export function ClaudeUsageStudyCard({
  study,
  week,
  onPrevWeek,
  onNextWeek,
  onToggleStar,
  onPinToHome,
  onSaveNotes,
  hideHeader = false,
}: StudyCardProps) {
  const [notesOpen, setNotesOpen] = useState(false);
  const [draftNotes, setDraftNotes] = useState(study.notes || "");
  const [savedToast, setSavedToast] = useState(false);

  const renderStudyContent = () => {
    switch (study.studyNumber) {
      case 1:
        return <Study01Almanac week={week} />;
      case 2:
        return <Study02Instrument week={week} />;
      case 3:
        return <Study03River week={week} />;
      case 4:
        return <Study04SolarDial week={week} />;
      case 5:
        return <Study05Calendar week={week} />;
      case 6:
        return <Study06Constellation week={week} />;
      case 7:
        return <Study07Forecast week={week} />;
      case 8:
        return <Study08Mosaic week={week} />;
      case 9:
        return <Study09Blueprint week={week} />;
      case 10:
        return <Study10Loom week={week} />;
      case 11:
        return <Study11Seismograph week={week} />;
      case 12:
        return <Study12Quotient week={week} />;
      default:
        return <Study01Almanac week={week} />;
    }
  };

  const snoFormatted = String(study.studyNumber).padStart(2, "0");

  return (
    <section
      className="study"
      style={{ "--strip": `${study.stripWidth}px` } as React.CSSProperties}
    >
      {!hideHeader && (
        <div className="studyhead">
          <div className="sno">{snoFormatted}</div>
          <div className="stitle">
            <div className="flex items-center gap-2">
              <h2>{study.title}</h2>
              {study.isPinnedToHome && (
                <span
                  style={{
                    font: "600 6.5px/1 var(--mono)",
                    letterSpacing: ".1em",
                    background: "rgba(124,139,90,0.16)",
                    color: "#556339",
                    padding: "3px 6px",
                    borderRadius: "999px",
                  }}
                >
                  ACTIVE IN HOME NOTCH
                </span>
              )}
            </div>
            <p>{study.subtitle}</p>
          </div>
          <div className="flex items-center gap-1.5">
            {onToggleStar && (
              <button
                type="button"
                onClick={() => onToggleStar(study.studyNumber)}
                title={
                  study.starred ? "Starred study" : "Star this study design"
                }
                className="p-1.5 rounded-full border border-[var(--line)] bg-[var(--paper-hi)] hover:bg-[var(--paper-lo)] transition-colors cursor-pointer"
              >
                <Star
                  className="w-3 h-3"
                  style={{
                    color: study.starred ? "#B5502F" : "#A2968A",
                    fill: study.starred ? "#B5502F" : "none",
                  }}
                />
              </button>
            )}
            {onPinToHome && (
              <button
                type="button"
                onClick={() => onPinToHome(study.studyNumber)}
                title="Use this study inside the NotchBox Home Widget"
                className="p-1.5 rounded-full border border-[var(--line)] bg-[var(--paper-hi)] hover:bg-[var(--paper-lo)] transition-colors cursor-pointer"
              >
                <Pin
                  className="w-3 h-3"
                  style={{
                    color: study.isPinnedToHome ? "#7C8B5A" : "#A2968A",
                    fill: study.isPinnedToHome ? "#7C8B5A" : "none",
                  }}
                />
              </button>
            )}
            {onSaveNotes && (
              <button
                type="button"
                onClick={() => setNotesOpen((v) => !v)}
                title="Design critique notes"
                className="p-1.5 rounded-full border border-[var(--line)] bg-[var(--paper-hi)] hover:bg-[var(--paper-lo)] transition-colors cursor-pointer"
              >
                <MessageSquareText
                  className="w-3 h-3"
                  style={{
                    color: study.notes ? "#B5502F" : "#A2968A",
                  }}
                />
              </button>
            )}
            <div className="tag">{study.tag}</div>
          </div>
        </div>
      )}

      {notesOpen && onSaveNotes && !hideHeader && (
        <div
          className="mb-2.5 p-2.5 rounded-xl border border-[var(--line)] flex items-center gap-2"
          style={{ background: "var(--paper-hi)" }}
        >
          <input
            type="text"
            value={draftNotes}
            onChange={(e) => setDraftNotes(e.target.value)}
            placeholder="Add design lab evaluation note for this study..."
            className="flex-1 text-xs bg-transparent outline-none text-[var(--ink)] font-sans"
          />
          <button
            type="button"
            onClick={() => {
              onSaveNotes(study.studyNumber, draftNotes);
              setSavedToast(true);
              setTimeout(() => setSavedToast(false), 1500);
            }}
            className="px-2.5 py-1 rounded-lg text-[10px] font-mono uppercase tracking-wider text-white cursor-pointer flex items-center gap-1"
            style={{ background: "var(--clay-deep)" }}
          >
            {savedToast ? <Check className="w-3 h-3" /> : null}
            {savedToast ? "Saved" : "Save Note"}
          </button>
        </div>
      )}

      {/* RENDER ACCORDING TO THE 3 ARCHITECTURAL FAMILIES */}
      {study.family === "thin-divider" && (
        <div className="tile tile-thin-divider">
          <RingPane week={week} />
          <div className="unified-right-pane">
            <WeekMatrixPane
              week={week}
              onPrevWeek={onPrevWeek}
              onNextWeek={onNextWeek}
              isUnifiedChild
            />
            {renderStudyContent()}
          </div>
        </div>
      )}

      {study.family === "column-box" && (
        <div className="tile tile-column-box">
          <RingPane week={week} />
          <WeekMatrixPane
            week={week}
            onPrevWeek={onPrevWeek}
            onNextWeek={onNextWeek}
          />
          {renderStudyContent()}
        </div>
      )}

      {study.family === "column-bottom-box" && (
        <div className="tile tile-column-bottom">
          <RingPane week={week} />
          <WeekMatrixPane
            week={week}
            onPrevWeek={onPrevWeek}
            onNextWeek={onNextWeek}
          />
          {renderStudyContent()}
        </div>
      )}
    </section>
  );
}
