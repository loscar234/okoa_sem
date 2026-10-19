# Phase 6: Recurrence Rules & Temporal Modeling Specification

## Overview

In OKOA SEM, recurring enforcement schedules represent recurring study and focus commitments defined by the user. Rather than relying on fragile cron strings or complex iCalendar (RFC 5545) RRULE parsers that introduce runtime ambiguity, OKOA SEM uses a clean, predictable, ISO-8601-aligned representation for recurring temporal patterns.

---

## 1. ISO-8601 Integer Day-of-Week Representation

### Data Format
Recurrence rules are represented in domain models as a `List<int>` where integers map directly to ISO-8601 calendar weekdays:

| Integer | Day of Week | ISO-8601 Standard | Dart `DateTime.weekday` Constant |
| :--- | :--- | :--- | :--- |
| `1` | Monday | `DateTime.monday` | `1` |
| `2` | Tuesday | `DateTime.tuesday` | `2` |
| `3` | Wednesday | `DateTime.wednesday` | `3` |
| `4` | Thursday | `DateTime.thursday` | `4` |
| `5` | Friday | `DateTime.friday` | `5` |
| `6` | Saturday | `DateTime.saturday` | `6` |
| `7` | Sunday | `DateTime.sunday` | `7` |

### Database Persistence
In the Drift SQLite schema (`LocalScheduleTemplates` table), `recurrenceRules` are persisted as serialized JSON text (e.g. `"[1,3,5]"`).
- **One-Time Schedules**: Persisted with an empty list: `[]` (stored as `"[]"` in SQLite).
- **Recurring Schedules**: Persisted as a non-empty, deduplicated, sorted JSON integer array (e.g. `"[1,2,3,4,5]"` for weekdays).

---

## 2. Time-Zone Policy Binding & Wall-Clock Strings

### Time Storage: 24-Hour Wall Clock
Template start and end times are stored as 24-hour wall-clock strings (`HH:mm`), e.g.:
- `startTime`: `"09:00"`
- `endTime`: `"11:30"`

### Timezone Policy Field (`timezonePolicy`)
Each template records a `timezonePolicy`:
- `'local'` (Default): The enforcement times evaluate against the device's local calendar and wall-clock time (`day.toLocal()`). If the user crosses daylight saving boundaries or changes local timezones, the study session shifts in UTC to remain pinned to 09:00 in local clock time.
- `'utc'`: Evaluates against UTC calendar days and hours.

This explicit separation decouples abstract recurring rules from concrete timeline instants until concrete [`ScheduleOccurrenceEntity`](file:///c:/Project/okoa_sem/apps/mobile/lib/features/schedules/domain/entities/schedule_occurrence_entity.dart) instances are generated.

---

## 3. Weekday Selector UI Component

### Component Architecture
The [`WeekdaySelector`](file:///c:/Project/okoa_sem/apps/mobile/lib/shared/widgets/weekday_selector.dart) component provides a responsive, accessible multi-day selection widget:
- **Keys**: Each day chip carries a dedicated test key (`Key('weekday_chip_$dayIndex')`).
- **Touch Targets**: Adheres to the minimum 48x48 dp accessibility guideline defined in Phase 4.
- **Visual Feedback**:
  - Selected state: Rendered with dynamic `accentColor` and prominent contrast text.
  - Unselected state: Rendered in elevated dark surface (`AppColors.surfaceElevated`) with muted border.
- **Validation**:
  - The form controller (`ScheduleFormController`) validates that recurring schedules select at least one weekday.
  - If no days are selected, a user-visible validation error (`'Please select at least one day for recurring schedules'`) prevents submission.
