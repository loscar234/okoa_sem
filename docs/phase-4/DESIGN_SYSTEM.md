# OKOA SEM — "Spatial Dark" Design System Specification
**Phase 4 UI Architecture & Visual Component Standards**

---

## 1. Visual Philosophy & Core Aesthetic

The OKOA SEM interface is built upon the **"Spatial Dark"** visual system. Designed for high-focus academic discipline and real-time behavioral enforcement, the aesthetic balances modern cyberpunk minimalism with calm, distraction-free ergonomics:

- **Deep Black Backgrounds**: Maximum battery savings on OLED mobile screens and ultra-high contrast for prolonged study sessions.
- **Layered Spatial Depth**: Replaces fuzzy, heavy drop shadows with subtle surface tone elevation and 1px hairline border strokes.
- **Vibrant Accent Energy**: High-energy neon accents set against midnight tones, guiding user attention to critical calls-to-action and enforcement statuses.
- **Micro-Geometry**: Fluid stadium pill contours for interactive elements juxtaposed against disciplined, softly rounded cards (`12px-16px`).

---

## 2. Color Palette & Surface Hierarchy

```
+---------------------------------------------------------------------------------+
|  Level 3: Modals, Active Dialogs & Bottom Sheets      [ #252529 ]               |
|    +-------------------------------------------------------------------------+  |
|    |  Level 2: Cards, List Items & Content Blocks     [ #1E1F24 ]            |  |
|    |    +-----------------------------------------------------------------+  |  |
|    |    |  Level 1: Scaffold Surface, AppBars & Panels   [ #141416 ]      |  |  |
|    |    |    +---------------------------------------------------------+  |  |  |
|    |    |    |  Level 0: OLED Canvas Ground Depth     [ #080809 ]      |  |  |  |
|    |    |    +---------------------------------------------------------+  |  |  |
|    |    +-----------------------------------------------------------------+  |  |
|    +-------------------------------------------------------------------------+  |
+---------------------------------------------------------------------------------+
```

### 2.1 Spatial Surface Tokens
| Token | Hex Value | Semantic Role |
| :--- | :--- | :--- |
| `canvas` | `#080809` | Root viewport backdrop; deep OLED black |
| `surfacePrimary` | `#141416` | Main screen body, AppBars, and persistent navigation |
| `surfaceElevated1` | `#1E1F24` | Primary interactive cards, list tiles, and input containers |
| `surfaceElevated2` | `#252529` | Floating action containers, popovers, modal sheets, and dialogs |
| `surfaceBorder` | `#2A2A30` | Subtle hairline outline (`1px solid`) on elevated surfaces |
| `surfaceHighlight` | `rgba(255, 255, 255, 0.06)` | Hover, active selection, or tap ripple highlight |

### 2.2 Dynamic Accent System
The OKOA SEM brand utilizes a customizable accent architecture allowing users to tailor their focus environment while preserving functional legibility:

| Accent Mode | Token | Hex Value | Description |
| :--- | :--- | :--- | :--- |
| **Default Brand** | `accentPink` | `#FF1493` | High-energy Neon Pink; primary brand identity |
| **Focus Cyber** | `accentCyan` | `#00E5FF` | Electric Cyan; calm analytical flow state |
| **Discipline Violet** | `accentViolet` | `#9D4EDD` | Deep Neon Violet; night study sessions |
| **Vitality Lime** | `accentLime` | `#00E676` | Laser Emerald; high-alert active movement |

### 2.3 Semantic Feedback Colors
| State | Hex Value | Semantic Meaning |
| :--- | :--- | :--- |
| **Success / Supported** | `#00E676` | Service active, permission granted, task completed |
| **Warning / Attention** | `#FFB300` | Permission required, approaching scheduled lockdown |
| **Destructive / Error** | `#FF1744` | Violation triggered, service killed, database failure |
| **Informational** | `#00E5FF` | Schedule updates, background sync events |

### 2.4 Text & Foreground Opacity Scale
Text contrast adheres to WCAG 2.1 AAA contrast ratios on dark backgrounds:
- **Primary Text**: Pure White (`#FFFFFF`, `100%` opacity) — Headings, main labels, primary button text.
- **Secondary Text**: Light Grey (`#A0A0A8`, `70%` opacity) — Subtitles, descriptions, timestamps, metadata.
- **Muted Text**: Mid Grey (`#5C5C66`, `40%` opacity) — Inactive icons, input placeholders, disabled elements.

---

## 3. Typography Scale & Hierarchy

OKOA SEM utilizes a geometric, modern sans-serif typeface hierarchy (Inter or system Roboto/SF Pro) calibrated for glanceable mobile readability:

| Style Name | Size | Weight | Tracking | Line Height | Usage |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `DisplayLarge` | `28sp` | Bold (`w700`) | `-0.6px` | `34px` | Hero metrics, countdown timers |
| `HeadingLarge` | `22sp` | SemiBold (`w600`) | `-0.4px` | `28px` | Screen titles, modal headings |
| `HeadingMedium` | `18sp` | SemiBold (`w600`) | `-0.2px` | `24px` | Card headers, section dividers |
| `BodyLarge` | `15sp` | Regular (`w400`) | `0px` | `22px` | Primary task titles, form values |
| `BodyMedium` | `13sp` | Regular (`w400`) | `+0.1px` | `18px` | Secondary text, task descriptions |
| `LabelSmall` | `11sp` | SemiBold (`w600`) | `+0.8px` | `14px` | Status badges, timestamps, tags (UPPERCASE) |

---

## 4. Layout, Geometry & Spacing System

### 4.1 8-Point Layout Grid
All margins, paddings, and component dimensions align strictly to an 8pt / 4pt grid:
- `xxs`: `4px` (tight icon gaps, badge interior padding)
- `xs`: `8px` (button interior padding, list tile item spacing)
- `sm`: `12px` (card content padding, dialog internal margins)
- `md`: `16px` (screen horizontal gutter, card exterior separation)
- `lg`: `24px` (section separators, modal sheet top padding)
- `xl`: `32px` (hero spacing, empty state spacing)

### 4.2 Corner Radii Tokens
- **Stadium / Pill (`999px`)**: Primary action buttons, filter chips, capability status badges.
- **Standard Card (`12px`)**: Content cards, list tiles, input text fields.
- **Modal Surface (`16px`)**: Bottom sheets, confirmation dialogs, floating snackbars.
- **Strict Rule**: No sharp `0px` rectangular corners on interactive elements; no skeuomorphic heavy drop shadows.

---

## 5. Standard Component Conventions

### 5.1 Buttons (`AppButton`)
1. **Primary Button**:
   - Shape: Continuous Stadium (`BorderRadius.circular(999)`).
   - Background: Active Accent Color (`#FF1493` by default).
   - Foreground: High-contrast Pure White text (`#FFFFFF`) with Bold weight.
   - Touch Target: Minimum height `48dp` for reliable mobile accessibility.
2. **Outlined / Secondary Button**:
   - Shape: Stadium (`BorderRadius.circular(999)`).
   - Border: `1px solid` with `#2A2A30` or subtle accent stroke.
   - Background: Transparent or subtle surface wash (`rgba(255, 255, 255, 0.04)`).
3. **Ghost / Text Button**:
   - Shape: Stadium with zero border; accent or secondary text color.

### 5.2 Layered Surface Cards (`AppCard`)
- Clean non-elevated `#1E1F24` background.
- Border stroke: `1px solid #2A2A30` (or dynamic active state border).
- Padding: Standard `16px` interior padding.
- Radii: `12px` uniform corner rounding.

### 5.3 Unified State Representations (`AppStateViews`)
Every feature screen must implement standardized representations for the three asynchronous states:
- **Loading State (`LoadingView`)**:
  - Centered circular progress indicator themed with the active brand accent (`#FF1493`).
  - Optional subtle skeleton pulse placeholder for list views.
- **Empty State (`EmptyStateView`)**:
  - Large minimal icon (`48dp`) rendered in muted grey (`#5C5C66`).
  - Clear heading ("No Active Tasks") and secondary guidance ("Tap + below to create a study block").
  - Embedded primary action button when relevant.
- **Error State (`ErrorView`)**:
  - Outlined alert card utilizing `#FF1744` Crimson stroke.
  - Clear user-facing message extracted from domain `Failure.message`.
  - Prominent **Retry** button wired to Riverpod `controller.loadData()`.

### 5.4 Status Badges (`StatusBadge`)
- Compact stadium pill (`height: 24dp`, `padding: 4px 8px`).
- Colored glowing dot indicator (`6dp x 6dp`) reflecting current status:
  - Green: `CapabilityStatus.supported` or task `Active`
  - Amber: `CapabilityStatus.permissionRequired` or `Pending`
  - Red: `CapabilityStatus.unsupported` or `Violated`
  - Grey: `Archived` or `Unknown`
- Label text formatted in `LabelSmall` uppercase tracking.
