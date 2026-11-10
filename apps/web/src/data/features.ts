export interface CoreFeature {
  id: string;
  title: string;
  category: "Scheduling" | "Enforcement" | "Movement" | "Accountability" | "Privacy";
  summary: string;
  details: readonly string[];
  accent: "pink" | "cyan" | "success" | "warning";
}

export const CORE_FEATURES: readonly CoreFeature[] = [
  {
    id: "structured-schedules",
    title: "Structured Study Schedules",
    category: "Scheduling",
    summary:
      "Plan one-time sessions for specific calendar dates or recurring weekly commitments synchronized to your exact device timezone.",
    details: [
      "Chronological daily Agenda and Home task overview tracking scheduled, active, completed, overridden, and missed windows.",
      "7:00 AM daily planning accountability checks encourage building each day's plan before focus hours start.",
      "Occurrence evaluation enforces the exact full calendar date, active time window, and status so past tasks never accidentally reactivate.",
    ],
    accent: "pink",
  },
  {
    id: "native-app-blocking",
    title: "Native Android App Blocking",
    category: "Enforcement",
    summary:
      "Block chosen distracting apps cleanly on-device during active sessions without needing laptops, cables, or root access.",
    details: [
      "Powered natively by an Android Accessibility Service, Usage Access monitor, overlay screen, and sticky Foreground Service.",
      "Launches an instant full-screen Restriction Wall over selected distracting packages during strict sessions.",
      "Resilient across app backgrounding, locked screens, and rapid app switching with local SQLite rule state.",
    ],
    accent: "pink",
  },
  {
    id: "movement-tasks-and-gating",
    title: "Step Tracking & Movement-Gated Unlocking",
    category: "Movement",
    summary:
      "Complete daily physical step goals or optionally pair movement targets with conditional access to selected apps.",
    details: [
      "Uses Android hardware pedometer sensors (step counter and step detector) with estimated distance (~0.762 meters per step).",
      "In combined Movement + App Restriction mode, selected apps unlock only while active walking is detected (12 qualifying steps inside a 15-second window) and grant a 20-second lease.",
      "When movement stops, selected apps automatically re-lock — while strict Application Restriction tasks always take priority over movement unlocks.",
    ],
    accent: "cyan",
  },
  {
    id: "accountability-and-overrides",
    title: "Controlled Overrides & M-Pesa Resolution",
    category: "Accountability",
    summary:
      "Built-in friction protects your goals against impulsive quitting, with explicit emergency limits and optional M-Pesa override resolution.",
    details: [
      "Standard emergency overrides are capped (maximum 2 uses per day within a 30-minute window) and logged on the timeline.",
      "Paid overrides integrate Safaricom M-Pesa Daraja STK Push (default KES 20, capped at 3 paid overrides per task) for full release or partial rescheduling.",
      "Every override and session completion syncs cleanly once connectivity is available.",
    ],
    accent: "warning",
  },
  {
    id: "spatial-dark-and-offline-first",
    title: "OLED Spatial Dark UI & Offline-First Sync",
    category: "Privacy",
    summary:
      "Deep #08080D Spatial Dark interface with continuous accent spectrum customization, Drift SQLite offline persistence, and on-device enforcement.",
    details: [
      "Core task evaluation and app-blocking decisions execute locally on your phone even when offline or in airplane mode.",
      "Continuous Spatial Theme Color gradient slider customizes your accent glow without sacrificing OLED contrast.",
      "Secure session management allows signing out, reviewing device sessions, and permanently deleting cloud account data.",
    ],
    accent: "success",
  },
] as const;

export interface ModeComparisonRow {
  mode: string;
  taskType: "TIME" | "APPLICATION" | "MOVEMENT" | "MOVEMENT + APPS";
  whenItTriggers: string;
  restrictionBehavior: string;
  unlockCondition: string;
}

export const TASK_MODE_COMPARISONS: readonly ModeComparisonRow[] = [
  {
    mode: "Time Task",
    taskType: "TIME",
    whenItTriggers: "Active during the scheduled calendar date and start–end time window.",
    restrictionBehavior:
      "Tracks focus duration and commitment completion without locking installed applications.",
    unlockCondition: "Completes when the focus session is finished or window ends.",
  },
  {
    mode: "Application Restriction Task",
    taskType: "APPLICATION",
    whenItTriggers: "Active during the scheduled date and start–end time window.",
    restrictionBehavior:
      "Strictly blocks selected distracting apps via the full-screen Restriction Wall.",
    unlockCondition:
      "Always enforces strictly until completion, expiry, or an explicit logged override; overrides movement leases.",
  },
  {
    mode: "Standalone Movement Task",
    taskType: "MOVEMENT",
    whenItTriggers: "Trackable anytime on its scheduled date or paired with a time window.",
    restrictionBehavior:
      "Tracks real-time hardware step counts, pace, and estimated distance toward your step goal without blocking apps.",
    unlockCondition: "Completes as soon as qualifying step target is reached.",
  },
  {
    mode: "Movement + Restricted Apps Mode",
    taskType: "MOVEMENT + APPS",
    whenItTriggers: "Active during the scheduled window when restricted apps are paired to a movement task.",
    restrictionBehavior:
      "Shows live step progress on the Restriction Wall and keeps paired distracting apps locked while stationary.",
    unlockCondition:
      "Grants a temporary 20-second unlock lease only after 12 qualifying steps in 15 seconds, automatically re-locking when you stop moving.",
  },
] as const;
