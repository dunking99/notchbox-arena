"use client";

import React, { useState } from "react";
import type {
  WeeklyTelemetryData,
  StudyDefinition,
  INITIAL_NOTCH_HOME_STATE,
} from "@/lib/notchbox-seed";
import { ClaudeUsageStudyCard } from "./ClaudeUsageStudies";
import {
  Play,
  Pause,
  SkipForward,
  SkipBack,
  ShieldCheck,
  Wifi,
  RefreshCw,
  FolderOpen,
  FileCode2,
  Pin,
  Sparkles,
  CheckCircle2,
  CircleDot,
} from "lucide-react";

type HomeStateType = typeof INITIAL_NOTCH_HOME_STATE;

interface NotchBoxHomeProps {
  week: WeeklyTelemetryData;
  studies: StudyDefinition[];
  pinnedStudy: StudyDefinition;
  homeState: HomeStateType;
  onPrevWeek: () => void;
  onNextWeek: () => void;
  onSelectPinnedStudy: (studyNumber: number) => void;
  onUpdateHomeState: (nextState: HomeStateType) => void;
}

export function NotchBoxHomeView({
  week,
  studies,
  pinnedStudy,
  homeState,
  onPrevWeek,
  onNextWeek,
  onSelectPinnedStudy,
  onUpdateHomeState,
}: NotchBoxHomeProps) {
  const [speedTesting, setSpeedTesting] = useState(false);

  const togglePlay = () => {
    onUpdateHomeState({
      ...homeState,
      spotify: {
        ...homeState.spotify,
        isPlaying: !homeState.spotify.isPlaying,
      },
    });
  };

  const toggleVpn = () => {
    onUpdateHomeState({
      ...homeState,
      network: {
        ...homeState.network,
        vpnConnected: !homeState.network.vpnConnected,
      },
    });
  };

  const triggerSpeedTest = () => {
    setSpeedTesting(true);
    setTimeout(() => {
      const jitterDown = 820 + Math.floor(Math.random() * 65);
      const jitterUp = 405 + Math.floor(Math.random() * 35);
      onUpdateHomeState({
        ...homeState,
        network: {
          ...homeState.network,
          downMbps: jitterDown,
          upMbps: jitterUp,
        },
      });
      setSpeedTesting(false);
    }, 600);
  };

  const toggleServer = (id: string) => {
    onUpdateHomeState({
      ...homeState,
      devServers: homeState.devServers.map((s) =>
        s.id === id
          ? {
              ...s,
              status: s.status === "running" ? "idle" : "running",
              cpuPct: s.status === "running" ? 0 : 1.8,
            }
          : s
      ),
    });
  };

  const spotifyPct = Math.round(
    (homeState.spotify.elapsedSec / homeState.spotify.durationSec) * 100
  );

  return (
    <div className="w-[630px] flex flex-col gap-4">
      {/* Mac Notch Widget Shell Header */}
      <div
        className="px-4 py-2.5 rounded-2xl flex items-center justify-between border border-white/80"
        style={{
          background: "#FFFFFF",
          boxShadow: "0 12px 28px -18px rgba(58,38,22,0.35)",
        }}
      >
        <div className="flex items-center gap-2.5">
          <span
            className="w-2.5 h-2.5 rounded-full"
            style={{ background: "var(--sage)" }}
          />
          <span
            style={{
              font: "600 9px/1 var(--mono)",
              letterSpacing: ".14em",
              color: "var(--ink)",
            }}
          >
            NOTCHBOX · HOME OUTLOOK
          </span>
          <span
            style={{
              font: "500 8px/1 var(--mono)",
              color: "var(--faint)",
            }}
          >
            macOS 16 · M4 Pro
          </span>
        </div>

        <div className="flex items-center gap-2">
          <span
            style={{
              font: "600 7.5px/1 var(--mono)",
              color: "var(--muted)",
              letterSpacing: ".06em",
            }}
          >
            ACTIVE AI TILE:
          </span>
          <select
            value={pinnedStudy.studyNumber}
            onChange={(e) => onSelectPinnedStudy(Number(e.target.value))}
            className="text-[10px] font-mono rounded-lg px-2 py-1 border border-[var(--line)] bg-[var(--paper-hi)] text-[var(--ink)] outline-none cursor-pointer"
          >
            {studies.map((s) => (
              <option key={s.studyNumber} value={s.studyNumber}>
                #{String(s.studyNumber).padStart(2, "0")} {s.title} (
                {s.family === "thin-divider"
                  ? "Thin Divider"
                  : s.family === "column-box"
                  ? "Column Box"
                  : "Column + Bottom"}
                )
              </option>
            ))}
          </select>
        </div>
      </div>

      {/* 1. Pinned Claude Usage Tile (630 x 300) */}
      <ClaudeUsageStudyCard
        study={pinnedStudy}
        week={week}
        onPrevWeek={onPrevWeek}
        onNextWeek={onNextWeek}
        hideHeader
      />

      {/* 2. Row of Two Visual Tiles: Apple Devices Battery Ribbon Box + Spotify Music Box */}
      <div className="grid grid-cols-2 gap-3.5">
        {/* APPLE DEVICES BATTERY TILE (Apple Charge Ribbons & Silhouettes) */}
        <div
          className="p-[9px] rounded-[24px] bg-white border border-white/85"
          style={{
            boxShadow:
              "inset 0 1px 0 #fff, 0 18px 40px -24px rgba(58,38,22,.45), 0 2px 8px rgba(58,38,22,.05)",
          }}
        >
          <div className="pane p-3.5 h-full flex flex-col justify-between gap-3">
            <div className="flex items-center justify-between">
              <span className="lbl">Apple Ecosystem · Charge Ribbons</span>
              <span
                style={{
                  font: "600 6.5px/1 var(--mono)",
                  color: "var(--sage)",
                  letterSpacing: ".08em",
                }}
              >
                4 CONNECTED
              </span>
            </div>

            <div className="grid grid-cols-2 gap-2.5">
              {homeState.devices.map((dev) => {
                const isHigh = dev.batteryPct >= 80;
                const ribbonColor = isHigh ? "#7C8B5A" : "#D97757";
                return (
                  <div
                    key={dev.id}
                    className="p-2.5 rounded-2xl flex flex-col justify-between gap-2"
                    style={{
                      background: "rgba(255,255,255,0.62)",
                      border: "1px solid rgba(58,40,28,0.08)",
                    }}
                  >
                    <div className="flex items-center justify-between">
                      {/* Minimal Apple Device Silhouette SVG */}
                      <div
                        className="w-7 h-7 rounded-xl flex items-center justify-center"
                        style={{ background: "var(--paper-lo)" }}
                      >
                        {dev.kind === "mac" && (
                          <svg
                            viewBox="0 0 24 24"
                            className="w-4 h-4 stroke-[var(--ink)]"
                            fill="none"
                            strokeWidth="1.8"
                          >
                            <rect x="3" y="8" width="18" height="8" rx="2.5" />
                            <circle cx="17" cy="12" r="0.8" fill="currentColor" />
                          </svg>
                        )}
                        {dev.kind === "iphone" && (
                          <svg
                            viewBox="0 0 24 24"
                            className="w-4 h-4 stroke-[var(--ink)]"
                            fill="none"
                            strokeWidth="1.8"
                          >
                            <rect x="7" y="3" width="10" height="18" rx="2.5" />
                            <line x1="10" y1="6" x2="14" y2="6" />
                          </svg>
                        )}
                        {dev.kind === "airpods" && (
                          <svg
                            viewBox="0 0 24 24"
                            className="w-4 h-4 stroke-[var(--ink)]"
                            fill="none"
                            strokeWidth="1.8"
                          >
                            <rect x="4" y="6" width="16" height="13" rx="4" />
                            <path d="M4 11h16" />
                          </svg>
                        )}
                        {dev.kind === "trackpad" && (
                          <svg
                            viewBox="0 0 24 24"
                            className="w-4 h-4 stroke-[var(--ink)]"
                            fill="none"
                            strokeWidth="1.8"
                          >
                            <rect x="3" y="7" width="18" height="10" rx="2" />
                            <line x1="12" y1="14" x2="12" y2="17" />
                          </svg>
                        )}
                      </div>
                      <div className="text-right">
                        <div
                          style={{
                            font: "600 12px/1 var(--sans)",
                            color: "var(--ink)",
                          }}
                        >
                          {dev.batteryPct}%
                        </div>
                        <div
                          style={{
                            font: "500 6.5px/1 var(--mono)",
                            color: "var(--faint)",
                            marginTop: "2px",
                          }}
                        >
                          {dev.detail}
                        </div>
                      </div>
                    </div>

                    <div>
                      <div
                        style={{
                          font: "600 8.5px/1.2 var(--sans)",
                          color: "var(--ink)",
                          marginBottom: "4px",
                        }}
                      >
                        {dev.name}
                      </div>
                      {/* Apple Charge Ribbon Pill */}
                      <div
                        style={{
                          height: "6px",
                          borderRadius: "999px",
                          background: "var(--track)",
                          overflow: "hidden",
                          position: "relative",
                        }}
                      >
                        <div
                          style={{
                            width: `${dev.batteryPct}%`,
                            height: "100%",
                            borderRadius: "999px",
                            background: ribbonColor,
                          }}
                        />
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        </div>

        {/* SPOTIFY NOW PLAYING TILE */}
        <div
          className="p-[9px] rounded-[24px] bg-white border border-white/85"
          style={{
            boxShadow:
              "inset 0 1px 0 #fff, 0 18px 40px -24px rgba(58,38,22,.45), 0 2px 8px rgba(58,38,22,.05)",
          }}
        >
          <div className="pane p-3.5 h-full flex flex-col justify-between gap-3">
            <div className="flex items-center justify-between">
              <span className="lbl">Spotify · Audio Stream</span>
              <span
                style={{
                  font: "600 6.5px/1 var(--mono)",
                  color: "var(--clay-deep)",
                  letterSpacing: ".06em",
                }}
              >
                LOSSLESS · 24-BIT
              </span>
            </div>

            <div className="flex items-center gap-3.5 my-auto">
              {/* Warm Vinyl / Sleeve Disc Visual */}
              <div
                className="w-16 h-16 rounded-2xl relative flex items-center justify-center shrink-0"
                style={{
                  background:
                    "radial-gradient(circle at 30% 30%, #D97757 0%, #83331D 70%, #4E1E10 100%)",
                  boxShadow: "0 8px 18px -8px rgba(131,51,29,0.55)",
                }}
              >
                <div
                  className="w-6 h-6 rounded-full flex items-center justify-center"
                  style={{
                    background: "var(--paper-hi)",
                    border: "2px solid rgba(31,30,29,0.2)",
                  }}
                >
                  <div
                    className="w-1.5 h-1.5 rounded-full"
                    style={{ background: "var(--ink)" }}
                  />
                </div>
              </div>

              <div className="flex-1 min-w-0">
                <div
                  style={{
                    font: "500 16px/1.15 var(--serif)",
                    color: "var(--ink)",
                  }}
                  className="truncate"
                >
                  {homeState.spotify.title}
                </div>
                <div
                  style={{
                    font: "500 10.5px/1.3 var(--sans)",
                    color: "var(--muted)",
                    marginTop: "2px",
                  }}
                >
                  {homeState.spotify.artist} · <em>{homeState.spotify.album}</em>
                </div>
                <div
                  style={{
                    font: "500 7px/1 var(--mono)",
                    color: "var(--faint)",
                    marginTop: "5px",
                  }}
                >
                  OUTPUT: {homeState.spotify.device.toUpperCase()}
                </div>
              </div>
            </div>

            {/* Scrubber & Tactile Controls */}
            <div className="flex flex-col gap-2">
              <div className="flex items-center gap-2">
                <span
                  style={{
                    font: "500 7px/1 var(--mono)",
                    color: "var(--muted)",
                  }}
                >
                  1:18
                </span>
                <div
                  className="flex-1 h-1.5 rounded-full overflow-hidden"
                  style={{ background: "var(--track)" }}
                >
                  <div
                    style={{
                      width: `${spotifyPct}%`,
                      height: "100%",
                      background: "var(--clay-deep)",
                      borderRadius: "999px",
                    }}
                  />
                </div>
                <span
                  style={{
                    font: "500 7px/1 var(--mono)",
                    color: "var(--muted)",
                  }}
                >
                  2:05
                </span>
              </div>

              <div className="flex items-center justify-between pt-0.5">
                <div className="flex items-center gap-1">
                  {[45, 80, 60, 95, 50, 70, 40].map((h, idx) => (
                    <span
                      key={idx}
                      style={{
                        width: "2.5px",
                        height: `${
                          homeState.spotify.isPlaying ? h * 0.14 : 3
                        }px`,
                        background: "var(--clay-deep)",
                        borderRadius: "1px",
                        display: "block",
                        transition: "height 0.2s ease",
                      }}
                    />
                  ))}
                </div>
                <div className="flex items-center gap-2">
                  <button
                    type="button"
                    className="p-1.5 rounded-lg hover:bg-[var(--paper-lo)] text-[var(--muted)] cursor-pointer"
                    aria-label="Previous track"
                  >
                    <SkipBack className="w-3.5 h-3.5" />
                  </button>
                  <button
                    type="button"
                    onClick={togglePlay}
                    className="w-7 h-7 rounded-xl flex items-center justify-center text-white cursor-pointer"
                    style={{ background: "var(--clay-deep)" }}
                    aria-label={
                      homeState.spotify.isPlaying ? "Pause" : "Play"
                    }
                  >
                    {homeState.spotify.isPlaying ? (
                      <Pause className="w-3.5 h-3.5" />
                    ) : (
                      <Play className="w-3.5 h-3.5 ml-0.5" />
                    )}
                  </button>
                  <button
                    type="button"
                    className="p-1.5 rounded-lg hover:bg-[var(--paper-lo)] text-[var(--muted)] cursor-pointer"
                    aria-label="Next track"
                  >
                    <SkipForward className="w-3.5 h-3.5" />
                  </button>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>

      {/* 3. Row of Two Visual Tiles: Wi-Fi + NordVPN Box AND Dev Servers + Bar Telemetry Box */}
      <div className="grid grid-cols-2 gap-3.5">
        {/* WI-FI + NORDVPN TILE */}
        <div
          className="p-[9px] rounded-[24px] bg-white border border-white/85"
          style={{
            boxShadow:
              "inset 0 1px 0 #fff, 0 18px 40px -24px rgba(58,38,22,.45), 0 2px 8px rgba(58,38,22,.05)",
          }}
        >
          <div className="pane p-3.5 h-full flex flex-col justify-between gap-3">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-1.5">
                <Wifi className="w-3.5 h-3.5 text-[var(--clay-deep)]" />
                <span className="lbl">{homeState.network.ssid}</span>
              </div>
              <button
                type="button"
                onClick={toggleVpn}
                className="px-2 py-0.5 rounded-full flex items-center gap-1 cursor-pointer"
                style={{
                  background: homeState.network.vpnConnected
                    ? "rgba(124,139,90,0.18)"
                    : "rgba(181,80,47,0.15)",
                  color: homeState.network.vpnConnected
                    ? "#4F5B34"
                    : "var(--clay-deep)",
                  font: "600 6.5px/1 var(--mono)",
                }}
              >
                <ShieldCheck className="w-3 h-3" />
                {homeState.network.vpnConnected
                  ? `NORDVPN · ${homeState.network.vpnNode.toUpperCase()}`
                  : "VPN PAUSED"}
              </button>
            </div>

            {/* Speed Test Visual Bars (Down / Up) */}
            <div className="grid grid-cols-2 gap-2.5 my-auto">
              <div
                className="p-2.5 rounded-xl"
                style={{
                  background: "rgba(255,255,255,0.58)",
                  border: "1px solid rgba(58,40,28,0.08)",
                }}
              >
                <div className="flex items-baseline justify-between">
                  <span
                    style={{
                      font: "600 6px/1 var(--mono)",
                      color: "var(--faint)",
                    }}
                  >
                    DOWNLINK
                  </span>
                  <span
                    style={{
                      font: "500 6px/1 var(--mono)",
                      color: "var(--sage)",
                    }}
                  >
                    {homeState.network.pingMs} ms
                  </span>
                </div>
                <div
                  style={{
                    font: "600 16px/1.1 var(--serif)",
                    color: "var(--ink)",
                    marginTop: "3px",
                  }}
                >
                  {homeState.network.downMbps}{" "}
                  <span
                    style={{
                      font: "500 7px/1 var(--mono)",
                      color: "var(--muted)",
                    }}
                  >
                    Mbps
                  </span>
                </div>
                <div
                  className="mt-2 h-1.5 rounded-full overflow-hidden"
                  style={{ background: "var(--track)" }}
                >
                  <div
                    style={{
                      width: `${Math.min(
                        100,
                        Math.round(homeState.network.downMbps / 10)
                      )}%`,
                      height: "100%",
                      background: "var(--clay-deep)",
                    }}
                  />
                </div>
              </div>

              <div
                className="p-2.5 rounded-xl"
                style={{
                  background: "rgba(255,255,255,0.58)",
                  border: "1px solid rgba(58,40,28,0.08)",
                }}
              >
                <div className="flex items-baseline justify-between">
                  <span
                    style={{
                      font: "600 6px/1 var(--mono)",
                      color: "var(--faint)",
                    }}
                  >
                    UPLINK
                  </span>
                  <span
                    style={{
                      font: "500 6px/1 var(--mono)",
                      color: "var(--muted)",
                    }}
                  >
                    {homeState.network.vpnProtocol}
                  </span>
                </div>
                <div
                  style={{
                    font: "600 16px/1.1 var(--serif)",
                    color: "var(--ink)",
                    marginTop: "3px",
                  }}
                >
                  {homeState.network.upMbps}{" "}
                  <span
                    style={{
                      font: "500 7px/1 var(--mono)",
                      color: "var(--muted)",
                    }}
                  >
                    Mbps
                  </span>
                </div>
                <div
                  className="mt-2 h-1.5 rounded-full overflow-hidden"
                  style={{ background: "var(--track)" }}
                >
                  <div
                    style={{
                      width: `${Math.min(
                        100,
                        Math.round(homeState.network.upMbps / 6)
                      )}%`,
                      height: "100%",
                      background: "var(--clay)",
                    }}
                  />
                </div>
              </div>
            </div>

            <div className="flex items-center justify-between border-t border-[var(--line)] pt-2">
              <span
                style={{
                  font: "500 6.5px/1 var(--mono)",
                  color: "var(--muted)",
                }}
              >
                SESSION USAGE: <b>{homeState.network.weeklyDataGb} GB</b>
              </span>
              <button
                type="button"
                onClick={triggerSpeedTest}
                className="flex items-center gap-1 px-2 py-1 rounded-md text-[7px] font-mono uppercase tracking-wider bg-[var(--paper-lo)] hover:bg-[#E2D4C3] text-[var(--ink)] cursor-pointer"
              >
                <RefreshCw
                  className={`w-2.5 h-2.5 ${
                    speedTesting ? "animate-spin" : ""
                  }`}
                />
                {speedTesting ? "Testing..." : "Speed Test"}
              </button>
            </div>
          </div>
        </div>

        {/* DEV SERVERS + UNDERSTATED BAR TELEMETRY (Storage, CPU Bar, Memory GB Bar) */}
        <div
          className="p-[9px] rounded-[24px] bg-white border border-white/85"
          style={{
            boxShadow:
              "inset 0 1px 0 #fff, 0 18px 40px -24px rgba(58,38,22,.45), 0 2px 8px rgba(58,38,22,.05)",
          }}
        >
          <div className="pane p-3.5 h-full flex flex-col justify-between gap-2.5">
            {/* Local Dev Servers */}
            <div>
              <div className="flex items-center justify-between mb-1.5">
                <span className="lbl">Local Dev Servers</span>
                <span
                  style={{
                    font: "600 6px/1 var(--mono)",
                    color: "var(--sage)",
                  }}
                >
                  {
                    homeState.devServers.filter((s) => s.status === "running")
                      .length
                  }{" "}
                  ACTIVE PORTS
                </span>
              </div>
              <div className="grid grid-cols-2 gap-1.5">
                {homeState.devServers.map((srv) => {
                  const isRun = srv.status === "running";
                  return (
                    <button
                      key={srv.id}
                      type="button"
                      onClick={() => toggleServer(srv.id)}
                      className="px-2 py-1.5 rounded-lg flex items-center justify-between text-left cursor-pointer transition-colors"
                      style={{
                        background: isRun
                          ? "rgba(255,255,255,0.68)"
                          : "rgba(232,220,205,0.45)",
                        border: "1px solid rgba(58,40,28,0.08)",
                      }}
                    >
                      <div className="flex items-center gap-1.5 min-w-0">
                        <span
                          className="w-2 h-2 rounded-full shrink-0"
                          style={{
                            background: isRun ? "var(--sage)" : "var(--faint)",
                          }}
                        />
                        <span
                          style={{
                            font: "600 7.5px/1 var(--sans)",
                            color: "var(--ink)",
                          }}
                          className="truncate"
                        >
                          {srv.name}
                        </span>
                      </div>
                      <span
                        style={{
                          font: "600 6.5px/1 var(--mono)",
                          color: isRun ? "var(--clay-deep)" : "var(--faint)",
                        }}
                      >
                        :{srv.port}
                      </span>
                    </button>
                  );
                })}
              </div>
            </div>

            <div className="rule" />

            {/* Clean Bar-Based Telemetry (CPU bar, Memory GB bar, Storage bar - no bloated chart) */}
            <div className="flex flex-col gap-2">
              <div className="flex items-center justify-between">
                <span className="lbl">Mac mini Telemetry</span>
                <span
                  style={{
                    font: "500 6px/1 var(--mono)",
                    color: "var(--muted)",
                  }}
                >
                  {homeState.telemetry.thermalState}
                </span>
              </div>

              {/* CPU Bar */}
              <div className="flex items-center gap-2">
                <span
                  style={{
                    font: "600 6.5px/1 var(--mono)",
                    color: "var(--muted)",
                    width: "36px",
                  }}
                >
                  CPU
                </span>
                <div
                  className="flex-1 h-2 rounded-full overflow-hidden"
                  style={{ background: "var(--track)" }}
                >
                  <div
                    style={{
                      width: `${homeState.telemetry.cpuPct}%`,
                      height: "100%",
                      background: "var(--clay-deep)",
                      borderRadius: "999px",
                    }}
                  />
                </div>
                <span
                  style={{
                    font: "600 6.5px/1 var(--mono)",
                    color: "var(--ink)",
                    width: "54px",
                    textAlign: "right",
                  }}
                >
                  {homeState.telemetry.cpuPct}% load
                </span>
              </div>

              {/* Memory GB Bar */}
              <div className="flex items-center gap-2">
                <span
                  style={{
                    font: "600 6.5px/1 var(--mono)",
                    color: "var(--muted)",
                    width: "36px",
                  }}
                >
                  MEM
                </span>
                <div
                  className="flex-1 h-2 rounded-full overflow-hidden"
                  style={{ background: "var(--track)" }}
                >
                  <div
                    style={{
                      width: `${Math.round(
                        (homeState.telemetry.memUsedGb /
                          homeState.telemetry.memTotalGb) *
                          100
                      )}%`,
                      height: "100%",
                      background: "var(--clay)",
                      borderRadius: "999px",
                    }}
                  />
                </div>
                <span
                  style={{
                    font: "600 6.5px/1 var(--mono)",
                    color: "var(--ink)",
                    width: "54px",
                    textAlign: "right",
                  }}
                >
                  {homeState.telemetry.memUsedGb}/{homeState.telemetry.memTotalGb}G
                </span>
              </div>

              {/* SSD Storage Bar */}
              <div className="flex items-center gap-2">
                <span
                  style={{
                    font: "600 6.5px/1 var(--mono)",
                    color: "var(--muted)",
                    width: "36px",
                  }}
                >
                  SSD
                </span>
                <div
                  className="flex-1 h-2 rounded-full overflow-hidden"
                  style={{ background: "var(--track)" }}
                >
                  <div
                    style={{
                      width: `${Math.round(
                        (homeState.telemetry.storageUsedGb /
                          homeState.telemetry.storageTotalGb) *
                          100
                      )}%`,
                      height: "100%",
                      background: "var(--sage)",
                      borderRadius: "999px",
                    }}
                  />
                </div>
                <span
                  style={{
                    font: "600 6.5px/1 var(--mono)",
                    color: "var(--ink)",
                    width: "54px",
                    textAlign: "right",
                  }}
                >
                  {homeState.telemetry.storageUsedGb}/
                  {homeState.telemetry.storageTotalGb}G
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}

export function NotchBoxFolderAndTrayView({
  mode,
  homeState,
}: {
  mode: "folder" | "tray";
  homeState: HomeStateType;
}) {
  return (
    <div
      className="w-[630px] p-[9px] rounded-[26px] bg-white border border-white/85"
      style={{
        boxShadow:
          "inset 0 1px 0 #fff, 0 20px 46px -26px rgba(58,38,22,.5), 0 2px 8px rgba(58,38,22,.06)",
      }}
    >
      <div className="pane p-5 flex flex-col gap-4">
        <div className="flex items-center justify-between">
          <div>
            <div className="eyebrow">
              {mode === "folder"
                ? "NotchBox · Workspace Folders"
                : "NotchBox · Quick-Drop File Tray"}
            </div>
            <h2
              style={{
                font: "500 22px/1.15 var(--serif)",
                color: "var(--ink)",
                marginTop: "4px",
              }}
            >
              {mode === "folder"
                ? "Watched local project directories"
                : "Staged notch shelf & vector assets"}
            </h2>
          </div>
          <span className="tag">
            {mode === "folder" ? "4 DIRECTORIES" : "4 STAGED FILES"}
          </span>
        </div>

        <div className="rule" />

        {mode === "folder" ? (
          <div className="grid grid-cols-2 gap-3">
            {homeState.folders.map((f) => (
              <div
                key={f.name}
                className="p-3.5 rounded-2xl flex flex-col justify-between gap-2.5"
                style={{
                  background: "rgba(255,255,255,0.65)",
                  border: "1px solid rgba(58,40,28,0.09)",
                }}
              >
                <div className="flex items-center justify-between">
                  <div className="flex items-center gap-2">
                    <FolderOpen className="w-4 h-4 text-[var(--clay-deep)]" />
                    <span
                      style={{
                        font: "600 11px/1.2 var(--mono)",
                        color: "var(--ink)",
                      }}
                    >
                      {f.name}
                    </span>
                  </div>
                  <span className="tag">{f.tag}</span>
                </div>
                <div
                  className="flex items-center justify-between pt-1 border-t border-[var(--line)]"
                  style={{
                    font: "500 8.5px/1 var(--mono)",
                    color: "var(--muted)",
                  }}
                >
                  <span>{f.files} files</span>
                  <span>{f.size}</span>
                  <span>{f.updated}</span>
                </div>
              </div>
            ))}
          </div>
        ) : (
          <div className="grid grid-cols-2 gap-3">
            {homeState.trayItems.map((item) => (
              <div
                key={item.id}
                className="p-3.5 rounded-2xl flex flex-col justify-between gap-2.5"
                style={{
                  background: "rgba(255,255,255,0.65)",
                  border: "1px solid rgba(58,40,28,0.09)",
                }}
              >
                <div className="flex items-center justify-between">
                  <div className="flex items-center gap-2 min-w-0">
                    <FileCode2 className="w-4 h-4 text-[var(--clay-deep)] shrink-0" />
                    <span
                      style={{
                        font: "600 10.5px/1.2 var(--mono)",
                        color: "var(--ink)",
                      }}
                      className="truncate"
                    >
                      {item.name}
                    </span>
                  </div>
                  {item.pinned && (
                    <Pin className="w-3.5 h-3.5 text-[var(--sage)] shrink-0" />
                  )}
                </div>
                <div
                  className="flex items-center justify-between pt-1 border-t border-[var(--line)]"
                  style={{
                    font: "500 8.5px/1 var(--mono)",
                    color: "var(--muted)",
                  }}
                >
                  <span>{item.kind}</span>
                  <span>{item.size}</span>
                  <span style={{ color: "var(--clay-deep)" }}>
                    READY TO DRAG
                  </span>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
