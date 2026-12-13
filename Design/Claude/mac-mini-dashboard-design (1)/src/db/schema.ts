import {
  pgTable,
  serial,
  text,
  integer,
  real,
  boolean,
  jsonb,
  timestamp,
} from "drizzle-orm/pg-core";

export interface TopProjectItem {
  name: string;
  pct: number;
  tokensM: number;
  sessions: number;
  primaryModel: "Opus 5.5" | "Sonnet 5.5" | "Haiku 4.5";
}

export interface TopConversationItem {
  id: string;
  title: string;
  project: string;
  pct: number;
  tokensM: number;
  turns: number;
  model: "Opus 5.5" | "Sonnet 5.5" | "Haiku 4.5";
}

export const weeklyUsageSnapshots = pgTable("weekly_usage_snapshots", {
  id: serial("id").primaryKey(),
  weekCode: text("week_code").notNull().unique(), // e.g. "W48"
  weekNumber: integer("week_number").notNull(), // e.g. 48
  dateRangeShort: text("date_range_short").notNull(), // e.g. "23–29"
  monthLabel: text("month_label").notNull(), // e.g. "Nov"
  fullDateLabel: text("full_date_label").notNull(), // e.g. "23–29 Nov 2026"
  weeklyPct: integer("weekly_pct").notNull(), // e.g. 78
  fiveHourPct: integer("five_hour_pct").notNull(), // e.g. 71
  fiveHourReset: text("five_hour_reset").notNull(), // e.g. "resets 18:40"
  fiveHourLeft: text("five_hour_left").notNull(), // e.g. "2h 14m"
  weeklyResetDay: text("weekly_reset_day").notNull(), // e.g. "Mon 09:00"
  weeklyResetDate: text("weekly_reset_date").notNull(), // e.g. "30 Nov"
  totalTokensM: real("total_tokens_m").notNull(), // e.g. 11.4
  limitTokensM: real("limit_tokens_m").notNull(), // e.g. 14.6
  avgDailyTokensM: real("avg_daily_tokens_m").notNull(), // e.g. 1.63
  deltaPrevWeekPct: integer("delta_prev_week_pct").notNull(), // e.g. 12
  projectedResetPct: integer("projected_reset_pct").notNull(), // e.g. 82
  headroomPct: integer("headroom_pct").notNull(), // e.g. 18
  headroomTokensM: real("headroom_tokens_m").notNull(), // e.g. 2.6
  opusPct: integer("opus_pct").notNull(), // e.g. 47
  sonnetPct: integer("sonnet_pct").notNull(), // e.g. 40
  haikuPct: integer("haiku_pct").notNull(), // e.g. 13
  sessionsCount: integer("sessions_count").notNull(), // e.g. 34
  tokensPerSessionK: integer("tokens_per_session_k").notNull(), // e.g. 335
  peakDayLabel: text("peak_day_label").notNull(), // e.g. "Thu"
  peakHourLabel: text("peak_hour_label").notNull(), // e.g. "15:00"
  avgPeakHourLabel: text("avg_peak_hour_label").notNull(), // e.g. "15:10"
  windowsStarted: integer("windows_started").notNull(), // e.g. 18
  windowsActive: integer("windows_active").notNull(), // e.g. 13
  windowsMaxed: integer("windows_maxed").notNull(), // e.g. 4
  cacheHitPct: integer("cache_hit_pct").notNull(), // e.g. 84
  thinkingTokensPct: integer("thinking_tokens_pct").notNull(), // e.g. 64
  filesTouched: integer("files_touched").notNull(), // e.g. 142
  deepFocusHoursAvg: real("deep_focus_hours_avg").notNull(), // e.g. 4.2
  dailyTokensM: jsonb("daily_tokens_m").$type<number[]>().notNull(), // 7 numbers M..S
  dailyCumPct: jsonb("daily_cum_pct").$type<number[]>().notNull(), // 7 cumulative %
  matrixWeeks: jsonb("matrix_weeks").$type<number[][]>().notNull(), // 5x7 matrix
  matrixCaps: jsonb("matrix_caps").$type<number[]>().notNull(), // 5 cap %
  windowBars: jsonb("window_bars").$type<number[]>().notNull(), // 18 window % values
  topProjects: jsonb("top_projects").$type<TopProjectItem[]>().notNull(),
  topConversations: jsonb("top_conversations").$type<TopConversationItem[]>().notNull(),
  createdAt: timestamp("created_at").defaultNow().notNull(),
});

export const designStudies = pgTable("design_studies", {
  id: serial("id").primaryKey(),
  studyNumber: integer("study_number").notNull().unique(), // 1..12
  slug: text("slug").notNull().unique(),
  title: text("title").notNull(),
  subtitle: text("subtitle").notNull(),
  family: text("family").notNull(), // "thin-divider" | "column-box" | "column-bottom-box"
  familyIndex: integer("family_index").notNull(), // 1..4 within family
  tag: text("tag").notNull(),
  stripWidth: integer("strip_width").notNull(),
  starred: boolean("starred").default(false).notNull(),
  isPinnedToHome: boolean("is_pinned_to_home").default(false).notNull(),
  notes: text("notes").default("").notNull(),
  updatedAt: timestamp("updated_at").defaultNow().notNull(),
});

export const dashboardWidgetState = pgTable("dashboard_widget_state", {
  id: serial("id").primaryKey(),
  stateKey: text("state_key").notNull().unique(),
  payload: jsonb("payload").notNull(),
  updatedAt: timestamp("updated_at").defaultNow().notNull(),
});
