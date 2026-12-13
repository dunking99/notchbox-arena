import { NextRequest, NextResponse } from "next/server";
import { db, pool } from "@/db";
import {
  weeklyUsageSnapshots,
  designStudies,
  dashboardWidgetState,
} from "@/db/schema";
import {
  INITIAL_WEEKLY_SNAPSHOTS,
  INITIAL_STUDIES,
  INITIAL_NOTCH_HOME_STATE,
} from "@/lib/notchbox-seed";
import { asc, desc, eq } from "drizzle-orm";

let schemaEnsured = false;

async function ensureTablesAndSeed() {
  if (!schemaEnsured) {
    await pool.query(`
      CREATE TABLE IF NOT EXISTS weekly_usage_snapshots (
        id SERIAL PRIMARY KEY,
        week_code TEXT NOT NULL UNIQUE,
        week_number INTEGER NOT NULL,
        date_range_short TEXT NOT NULL,
        month_label TEXT NOT NULL,
        full_date_label TEXT NOT NULL,
        weekly_pct INTEGER NOT NULL,
        five_hour_pct INTEGER NOT NULL,
        five_hour_reset TEXT NOT NULL,
        five_hour_left TEXT NOT NULL,
        weekly_reset_day TEXT NOT NULL,
        weekly_reset_date TEXT NOT NULL,
        total_tokens_m REAL NOT NULL,
        limit_tokens_m REAL NOT NULL,
        avg_daily_tokens_m REAL NOT NULL,
        delta_prev_week_pct INTEGER NOT NULL,
        projected_reset_pct INTEGER NOT NULL,
        headroom_pct INTEGER NOT NULL,
        headroom_tokens_m REAL NOT NULL,
        opus_pct INTEGER NOT NULL,
        sonnet_pct INTEGER NOT NULL,
        haiku_pct INTEGER NOT NULL,
        sessions_count INTEGER NOT NULL,
        tokens_per_session_k INTEGER NOT NULL,
        peak_day_label TEXT NOT NULL,
        peak_hour_label TEXT NOT NULL,
        avg_peak_hour_label TEXT NOT NULL,
        windows_started INTEGER NOT NULL,
        windows_active INTEGER NOT NULL,
        windows_maxed INTEGER NOT NULL,
        cache_hit_pct INTEGER NOT NULL,
        thinking_tokens_pct INTEGER NOT NULL,
        files_touched INTEGER NOT NULL,
        deep_focus_hours_avg REAL NOT NULL,
        daily_tokens_m JSONB NOT NULL,
        daily_cum_pct JSONB NOT NULL,
        matrix_weeks JSONB NOT NULL,
        matrix_caps JSONB NOT NULL,
        window_bars JSONB NOT NULL,
        top_projects JSONB NOT NULL,
        top_conversations JSONB NOT NULL,
        created_at TIMESTAMP DEFAULT NOW() NOT NULL
      );

      CREATE TABLE IF NOT EXISTS design_studies (
        id SERIAL PRIMARY KEY,
        study_number INTEGER NOT NULL UNIQUE,
        slug TEXT NOT NULL UNIQUE,
        title TEXT NOT NULL,
        subtitle TEXT NOT NULL,
        family TEXT NOT NULL,
        family_index INTEGER NOT NULL,
        tag TEXT NOT NULL,
        strip_width INTEGER NOT NULL,
        starred BOOLEAN DEFAULT FALSE NOT NULL,
        is_pinned_to_home BOOLEAN DEFAULT FALSE NOT NULL,
        notes TEXT DEFAULT '' NOT NULL,
        updated_at TIMESTAMP DEFAULT NOW() NOT NULL
      );

      CREATE TABLE IF NOT EXISTS dashboard_widget_state (
        id SERIAL PRIMARY KEY,
        state_key TEXT NOT NULL UNIQUE,
        payload JSONB NOT NULL,
        updated_at TIMESTAMP DEFAULT NOW() NOT NULL
      );
    `);
    schemaEnsured = true;
  }

  const existingWeeks = await db
    .select()
    .from(weeklyUsageSnapshots)
    .orderBy(desc(weeklyUsageSnapshots.weekNumber));

  if (existingWeeks.length === 0) {
    for (const w of INITIAL_WEEKLY_SNAPSHOTS) {
      await db
        .insert(weeklyUsageSnapshots)
        .values(w)
        .onConflictDoNothing();
    }
  }

  const existingStudies = await db
    .select()
    .from(designStudies)
    .orderBy(asc(designStudies.studyNumber));

  if (existingStudies.length < 12) {
    for (const s of INITIAL_STUDIES) {
      await db
        .insert(designStudies)
        .values(s)
        .onConflictDoNothing();
    }
  }

  const existingHome = await db
    .select()
    .from(dashboardWidgetState)
    .where(eq(dashboardWidgetState.stateKey, "notch_home"));

  if (existingHome.length === 0) {
    await db
      .insert(dashboardWidgetState)
      .values({
        stateKey: "notch_home",
        payload: INITIAL_NOTCH_HOME_STATE,
      })
      .onConflictDoNothing();
  }
}

export async function GET() {
  try {
    await ensureTablesAndSeed();

    const weeks = await db
      .select()
      .from(weeklyUsageSnapshots)
      .orderBy(desc(weeklyUsageSnapshots.weekNumber));

    const studies = await db
      .select()
      .from(designStudies)
      .orderBy(asc(designStudies.studyNumber));

    const homeRow = await db
      .select()
      .from(dashboardWidgetState)
      .where(eq(dashboardWidgetState.stateKey, "notch_home"));

    return NextResponse.json({
      weeks: weeks.length > 0 ? weeks : INITIAL_WEEKLY_SNAPSHOTS,
      studies: studies.length > 0 ? studies : INITIAL_STUDIES,
      homeState:
        homeRow.length > 0 ? homeRow[0].payload : INITIAL_NOTCH_HOME_STATE,
    });
  } catch (error) {
    console.error("GET /api/notchbox error:", error);
    return NextResponse.json({
      weeks: INITIAL_WEEKLY_SNAPSHOTS,
      studies: INITIAL_STUDIES,
      homeState: INITIAL_NOTCH_HOME_STATE,
    });
  }
}

export async function POST(req: NextRequest) {
  try {
    await ensureTablesAndSeed();
    const body = await req.json();
    const { action } = body;

    if (action === "toggleStar") {
      const studyNumber = Number(body.studyNumber);
      const current = await db
        .select()
        .from(designStudies)
        .where(eq(designStudies.studyNumber, studyNumber));
      if (current.length > 0) {
        const nextVal = !current[0].starred;
        await db
          .update(designStudies)
          .set({ starred: nextVal, updatedAt: new Date() })
          .where(eq(designStudies.studyNumber, studyNumber));
      }
    } else if (action === "pinToHome") {
      const studyNumber = Number(body.studyNumber);
      await db
        .update(designStudies)
        .set({ isPinnedToHome: false, updatedAt: new Date() });
      await db
        .update(designStudies)
        .set({ isPinnedToHome: true, updatedAt: new Date() })
        .where(eq(designStudies.studyNumber, studyNumber));
    } else if (action === "saveNotes") {
      const studyNumber = Number(body.studyNumber);
      const notes = String(body.notes ?? "");
      await db
        .update(designStudies)
        .set({ notes, updatedAt: new Date() })
        .where(eq(designStudies.studyNumber, studyNumber));
    } else if (action === "updateHomeState") {
      await db
        .update(dashboardWidgetState)
        .set({ payload: body.homeState, updatedAt: new Date() })
        .where(eq(dashboardWidgetState.stateKey, "notch_home"));
    }

    const studies = await db
      .select()
      .from(designStudies)
      .orderBy(asc(designStudies.studyNumber));
    const homeRow = await db
      .select()
      .from(dashboardWidgetState)
      .where(eq(dashboardWidgetState.stateKey, "notch_home"));

    return NextResponse.json({
      ok: true,
      studies,
      homeState:
        homeRow.length > 0 ? homeRow[0].payload : INITIAL_NOTCH_HOME_STATE,
    });
  } catch (error) {
    console.error("POST /api/notchbox error:", error);
    return NextResponse.json(
      { ok: false, error: "Failed to persist update" },
      { status: 500 }
    );
  }
}
