"use client";

import React, { useEffect, useState } from "react";
import {
  INITIAL_WEEKLY_SNAPSHOTS,
  INITIAL_STUDIES,
  INITIAL_NOTCH_HOME_STATE,
  type WeeklyTelemetryData,
  type StudyDefinition,
} from "@/lib/notchbox-seed";
import {
  SharedSvgDefs,
  ClaudeUsageStudyCard,
} from "@/components/ClaudeUsageStudies";
import {
  NotchBoxHomeView,
  NotchBoxFolderAndTrayView,
} from "@/components/NotchBoxDashboard";
import {
  Sparkles,
  Home,
  Folder,
  Inbox,
  ChevronLeft,
  ChevronRight,
  Layers,
} from "lucide-react";

type ActiveTab = "design-lab" | "home" | "folder" | "tray";
type FamilyFilter =
  | "all"
  | "thin-divider"
  | "column-box"
  | "column-bottom-box"
  | "starred";

export default function NotchBoxAppPage() {
  const [activeTab, setActiveTab] = useState<ActiveTab>("design-lab");
  const [familyFilter, setFamilyFilter] = useState<FamilyFilter>("all");
  const [weeks, setWeeks] = useState<WeeklyTelemetryData[]>(
    INITIAL_WEEKLY_SNAPSHOTS
  );
  const [weekIndex, setWeekIndex] = useState<number>(0); // 0 = W48 (latest)
  const [studies, setStudies] = useState<StudyDefinition[]>(INITIAL_STUDIES);
  const [homeState, setHomeState] = useState(INITIAL_NOTCH_HOME_STATE);

  useEffect(() => {
    fetch("/api/notchbox")
      .then((res) => res.json())
      .then((data) => {
        if (Array.isArray(data.weeks) && data.weeks.length > 0) {
          setWeeks(data.weeks);
        }
        if (Array.isArray(data.studies) && data.studies.length === 12) {
          setStudies(data.studies);
        }
        if (data.homeState) {
          setHomeState(data.homeState);
        }
      })
      .catch((err) => {
        console.error("Failed to fetch initial notchbox state:", err);
      });
  }, []);

  const currentWeek = weeks[weekIndex] || INITIAL_WEEKLY_SNAPSHOTS[0];

  const handlePrevWeek = () => {
    setWeekIndex((prev) => (prev + 1) % weeks.length);
  };

  const handleNextWeek = () => {
    setWeekIndex((prev) => (prev - 1 + weeks.length) % weeks.length);
  };

  const handleToggleStar = async (studyNumber: number) => {
    setStudies((prev) =>
      prev.map((s) =>
        s.studyNumber === studyNumber ? { ...s, starred: !s.starred } : s
      )
    );
    try {
      const res = await fetch("/api/notchbox", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action: "toggleStar", studyNumber }),
      });
      const data = await res.json();
      if (data.ok && Array.isArray(data.studies)) {
        setStudies(data.studies);
      }
    } catch (e) {
      console.error(e);
    }
  };

  const handlePinToHome = async (studyNumber: number) => {
    setStudies((prev) =>
      prev.map((s) => ({
        ...s,
        isPinnedToHome: s.studyNumber === studyNumber,
      }))
    );
    try {
      const res = await fetch("/api/notchbox", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action: "pinToHome", studyNumber }),
      });
      const data = await res.json();
      if (data.ok && Array.isArray(data.studies)) {
        setStudies(data.studies);
      }
    } catch (e) {
      console.error(e);
    }
  };

  const handleSaveNotes = async (studyNumber: number, notes: string) => {
    setStudies((prev) =>
      prev.map((s) => (s.studyNumber === studyNumber ? { ...s, notes } : s))
    );
    try {
      const res = await fetch("/api/notchbox", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action: "saveNotes", studyNumber, notes }),
      });
      const data = await res.json();
      if (data.ok && Array.isArray(data.studies)) {
        setStudies(data.studies);
      }
    } catch (e) {
      console.error(e);
    }
  };

  const handleUpdateHomeState = async (
    nextState: typeof INITIAL_NOTCH_HOME_STATE
  ) => {
    setHomeState(nextState);
    try {
      await fetch("/api/notchbox", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action: "updateHomeState", homeState: nextState }),
      });
    } catch (e) {
      console.error(e);
    }
  };

  const pinnedStudy =
    studies.find((s) => s.isPinnedToHome) || studies[0] || INITIAL_STUDIES[0];

  const thinDividerStudies = studies.filter(
    (s) => s.family === "thin-divider"
  );
  const columnBoxStudies = studies.filter((s) => s.family === "column-box");
  const columnBottomStudies = studies.filter(
    (s) => s.family === "column-bottom-box"
  );

  const showGroup = (group: "thin-divider" | "column-box" | "column-bottom-box") =>
    familyFilter === "all" || familyFilter === group;

  return (
    <div className="nb-page">
      <SharedSvgDefs />

      {/* Top Mac Notch Navigation Dock (Daylight Editorial Style - No Dark Backgrounds) */}
      <nav
        className="w-[630px] p-1.5 rounded-full flex items-center justify-between border border-white/85"
        style={{
          background: "rgba(252, 249, 243, 0.92)",
          boxShadow:
            "inset 0 1px 0 #fff, 0 14px 32px -18px rgba(58, 38, 22, 0.35), 0 2px 6px rgba(58, 38, 22, 0.05)",
        }}
      >
        <div className="flex items-center gap-1">
          {[
            {
              id: "design-lab" as const,
              label: "Design Lab · 12 Studies",
              icon: Sparkles,
            },
            { id: "home" as const, label: "Home", icon: Home },
            { id: "folder" as const, label: "Folder", icon: Folder },
            { id: "tray" as const, label: "Tray", icon: Inbox },
          ].map((tab) => {
            const Icon = tab.icon;
            const active = activeTab === tab.id;
            return (
              <button
                key={tab.id}
                type="button"
                onClick={() => setActiveTab(tab.id)}
                className="px-3 py-1.5 rounded-full flex items-center gap-1.5 transition-all cursor-pointer"
                style={{
                  background: active ? "#B5502F" : "transparent",
                  color: active ? "#FFFFFF" : "var(--muted)",
                  font: "600 8.5px/1 var(--sans)",
                  letterSpacing: ".02em",
                  boxShadow: active
                    ? "0 4px 10px -4px rgba(181,80,47,0.55)"
                    : "none",
                }}
              >
                <Icon className="w-3 h-3" />
                {tab.label}
              </button>
            );
          })}
        </div>

        {/* Live Week Switcher in Dock */}
        <div
          className="flex items-center gap-1.5 px-2.5 py-1 rounded-full"
          style={{
            background: "var(--paper-lo)",
            border: "1px solid var(--line)",
          }}
        >
          <button
            type="button"
            onClick={handlePrevWeek}
            className="p-0.5 rounded hover:bg-white/60 text-[var(--muted)] cursor-pointer"
            title="Previous week"
          >
            <ChevronLeft className="w-3 h-3" />
          </button>
          <span
            style={{
              font: "600 8px/1 var(--mono)",
              color: "var(--ink)",
              letterSpacing: ".05em",
            }}
          >
            {currentWeek.weekCode} · {currentWeek.dateRangeShort}{" "}
            {currentWeek.monthLabel.toUpperCase()}
          </span>
          <button
            type="button"
            onClick={handleNextWeek}
            className="p-0.5 rounded hover:bg-white/60 text-[var(--muted)] cursor-pointer"
            title="Next week"
          >
            <ChevronRight className="w-3 h-3" />
          </button>
        </div>
      </nav>

      {/* ====================================================================
          TAB 1: DESIGN LAB — THE 12 WEEKLY SIDE COLUMN STUDIES
         ==================================================================== */}
      {activeTab === "design-lab" && (
        <>
          <header className="pagehead">
            <div className="eyebrow">NotchBox · Design Lab · 12 Studies</div>
            <h1>
              The weekly <em>side column</em>
            </h1>
            <p className="sub">
              Twelve distinct visual studies for the right-hand strip of the
              Claude Usage tile across three structural architectures:{" "}
              <strong>4 Thin Divider</strong> (01–04),{" "}
              <strong>4 Column Box</strong> (05–08), and{" "}
              <strong>4 Column Box + Bottom Horizontal Box</strong> (09–12).
            </p>
            <div className="meta">
              <span>{currentWeek.weekCode}</span>
              <i />
              <span>{currentWeek.fullDateLabel}</span>
              <i />
              <span>
                {currentWeek.weeklyPct}% weekly · {currentWeek.fiveHourPct}%
                5-hour
              </span>
              <i />
              <span>
                {currentWeek.totalTokensM.toFixed(1)}M tok ·{" "}
                {currentWeek.sessionsCount} sessions
              </span>
            </div>

            {/* Architecture Family Filter Bar */}
            <div className="flex flex-wrap items-center gap-1.5 mt-4">
              {[
                { id: "all" as const, label: "All 12 Studies" },
                {
                  id: "thin-divider" as const,
                  label: "I. Thin Divider (01–04)",
                },
                { id: "column-box" as const, label: "II. Column Box (05–08)" },
                {
                  id: "column-bottom-box" as const,
                  label: "III. Column + Bottom Box (09–12)",
                },
                {
                  id: "starred" as const,
                  label: `Starred (${studies.filter((s) => s.starred).length})`,
                },
              ].map((f) => {
                const active = familyFilter === f.id;
                return (
                  <button
                    key={f.id}
                    type="button"
                    onClick={() => setFamilyFilter(f.id)}
                    className="px-3 py-1.5 rounded-full transition-all cursor-pointer"
                    style={{
                      font: "600 7.5px/1 var(--mono)",
                      letterSpacing: ".09em",
                      textTransform: "uppercase",
                      background: active
                        ? "var(--ink)"
                        : "rgba(252,249,243,0.75)",
                      color: active ? "#FFFFFF" : "var(--muted)",
                      border: "1px solid var(--line)",
                    }}
                  >
                    {f.label}
                  </button>
                );
              })}
            </div>
          </header>

          {/* STARRED FILTER VIEW */}
          {familyFilter === "starred" && (
            <div className="flex flex-col gap-8">
              {studies
                .filter((s) => s.starred)
                .map((study) => (
                  <ClaudeUsageStudyCard
                    key={study.studyNumber}
                    study={study}
                    week={currentWeek}
                    onPrevWeek={handlePrevWeek}
                    onNextWeek={handleNextWeek}
                    onToggleStar={handleToggleStar}
                    onPinToHome={handlePinToHome}
                    onSaveNotes={handleSaveNotes}
                  />
                ))}
            </div>
          )}

          {/* GROUP I: THIN DIVIDER (01 - 04) */}
          {showGroup("thin-divider") && (
            <div className="flex flex-col gap-7">
              <div className="family-banner">
                <div className="family-banner-left">
                  <div className="family-banner-eyebrow">
                    Architecture I · Studies 01–04
                  </div>
                  <div className="family-banner-title">
                    Thin Divider — Unified Cream Surface
                  </div>
                  <div className="family-banner-desc">
                    The 5-week pill matrix and the full-height right strip share
                    one continuous pane divided by a 1px hairline rule.
                  </div>
                </div>
                <span className="tag">4 STUDIES · 282PX STRIP</span>
              </div>

              {thinDividerStudies.map((study) => (
                <ClaudeUsageStudyCard
                  key={study.studyNumber}
                  study={study}
                  week={currentWeek}
                  onPrevWeek={handlePrevWeek}
                  onNextWeek={handleNextWeek}
                  onToggleStar={handleToggleStar}
                  onPinToHome={handlePinToHome}
                  onSaveNotes={handleSaveNotes}
                />
              ))}
            </div>
          )}

          {/* GROUP II: COLUMN BOX (05 - 08) */}
          {showGroup("column-box") && (
            <div className="flex flex-col gap-7">
              <div className="family-banner">
                <div className="family-banner-left">
                  <div className="family-banner-eyebrow">
                    Architecture II · Studies 05–08
                  </div>
                  <div className="family-banner-title">
                    Column Box — Dedicated Right-Hand Card
                  </div>
                  <div className="family-banner-desc">
                    The weekly side column sits in its own distinct rounded
                    sub-pane separated by an 8px bento channel.
                  </div>
                </div>
                <span className="tag">4 STUDIES · 282PX BOX</span>
              </div>

              {columnBoxStudies.map((study) => (
                <ClaudeUsageStudyCard
                  key={study.studyNumber}
                  study={study}
                  week={currentWeek}
                  onPrevWeek={handlePrevWeek}
                  onNextWeek={handleNextWeek}
                  onToggleStar={handleToggleStar}
                  onPinToHome={handlePinToHome}
                  onSaveNotes={handleSaveNotes}
                />
              ))}
            </div>
          )}

          {/* GROUP III: COLUMN BOX + HORIZONTAL BOX AT BOTTOM (09 - 12) */}
          {showGroup("column-bottom-box") && (
            <div className="flex flex-col gap-7">
              <div className="family-banner">
                <div className="family-banner-left">
                  <div className="family-banner-eyebrow">
                    Architecture III · Studies 09–12
                  </div>
                  <div className="family-banner-title">
                    Column Box + Horizontal Box at Bottom
                  </div>
                  <div className="family-banner-desc">
                    Visual telemetry is split across two axes: a compact 208px
                    vertical column box on the right and a 408 × 66px horizontal
                    box spanning the bottom.
                  </div>
                </div>
                <span className="tag">4 STUDIES · 2-AXIS SPLIT</span>
              </div>

              {columnBottomStudies.map((study) => (
                <ClaudeUsageStudyCard
                  key={study.studyNumber}
                  study={study}
                  week={currentWeek}
                  onPrevWeek={handlePrevWeek}
                  onNextWeek={handleNextWeek}
                  onToggleStar={handleToggleStar}
                  onPinToHome={handlePinToHome}
                  onSaveNotes={handleSaveNotes}
                />
              ))}
            </div>
          )}
        </>
      )}

      {/* ====================================================================
          TAB 2: NOTCHBOX HOME — QUICK LOOK / OUTLOOK OVERVIEW
         ==================================================================== */}
      {activeTab === "home" && (
        <NotchBoxHomeView
          week={currentWeek}
          studies={studies}
          pinnedStudy={pinnedStudy}
          homeState={homeState}
          onPrevWeek={handlePrevWeek}
          onNextWeek={handleNextWeek}
          onSelectPinnedStudy={handlePinToHome}
          onUpdateHomeState={handleUpdateHomeState}
        />
      )}

      {/* ====================================================================
          TAB 3 & 4: FOLDER & TRAY VIEWS
         ==================================================================== */}
      {(activeTab === "folder" || activeTab === "tray") && (
        <NotchBoxFolderAndTrayView mode={activeTab} homeState={homeState} />
      )}
    </div>
  );
}
