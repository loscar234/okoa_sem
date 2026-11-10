export interface AppScreenshotSlot {
  order: number;
  id: string;
  fileStem: string;
  title: string;
  caption: string;
  essential: boolean;
  /** Public URL path under `apps/web/public` when a genuine screenshot file is added, otherwise null. */
  imagePath: string | null;
}

/**
 * Defines the 8 official Android app screenshot slots requested for OKOA SEM's
 * public product showcase (`apps/web/public/screenshots/`).
 *
 * When genuine mobile screenshots are uploaded, place them inside
 * `apps/web/public/screenshots/` using the corresponding `fileStem` (e.g.
 * `01-home-dashboard.png` / `.jpg` / `.webp`) or update `imagePath`.
 */
export const APP_SCREENSHOT_SLOTS: readonly AppScreenshotSlot[] = [
  {
    order: 1,
    id: "home-dashboard",
    fileStem: "01-home-dashboard",
    title: "Home / Dashboard",
    caption:
      "Main student dashboard showing active commitments, daily focus overview, and overall OKOA SEM interface.",
    essential: true,
    imagePath: null,
  },
  {
    order: 2,
    id: "task-scheduling",
    fileStem: "02-task-scheduling",
    title: "Task Scheduling",
    caption:
      "Creating and configuring time-window, app-restriction, and movement-gated schedules.",
    essential: true,
    imagePath: null,
  },
  {
    order: 3,
    id: "restriction-screen",
    fileStem: "03-restriction-screen",
    title: "Restriction Screen",
    caption:
      "Active Focus & Protection monitoring panel showing healthy enforcement status, active block timer, and locked distracting apps.",
    essential: true,
    imagePath: null,
  },
  {
    order: 4,
    id: "movement-tracking",
    fileStem: "04-movement-tracking",
    title: "Movement Tracking",
    caption:
      "Real-time step progress, distance estimation, and active movement lease unlock indicators.",
    essential: true,
    imagePath: null,
  },
  {
    order: 5,
    id: "task-progress",
    fileStem: "05-task-progress",
    title: "Task Progress",
    caption:
      "Completed study sessions, daily progress percentages, and agenda activity history.",
    essential: false,
    imagePath: null,
  },
  {
    order: 6,
    id: "settings",
    fileStem: "06-settings",
    title: "Settings",
    caption:
      "Spatial Theme Color gradient selector, fixed planning deadline status, permissions health, and account controls.",
    essential: false,
    imagePath: null,
  },
  {
    order: 7,
    id: "paid-override",
    fileStem: "07-paid-override",
    title: "Paid Override",
    caption:
      "M-Pesa Daraja STK Push override flow and full or partial schedule resolution confirmation.",
    essential: false,
    imagePath: null,
  },
  {
    order: 8,
    id: "login-registration",
    fileStem: "08-login-registration",
    title: "Login / Registration",
    caption:
      "Account onboarding, authentication, and permission education setup experience.",
    essential: false,
    imagePath: null,
  },
] as const;
