export interface PrivacySectionData {
  id: string;
  title: string;
  summary: string;
  bullets: readonly string[];
}

export const PRIVACY_SECTIONS: readonly PrivacySectionData[] = [
  {
    id: "account-and-cloud-data",
    title: "Account & Synced Data Stored on Our Backend",
    summary:
      "Based strictly on OKOA SEM's PostgreSQL/Prisma schema and NestJS authentication services, cloud sync stores only data needed for multi-device accounts and accountability.",
    bullets: [
      "Identity & Auth: email address, display name, bcrypt password hash, password reset token hashes, and SHA-256 refresh token hashes (7-day expiry) with device/session timestamps.",
      "Study & Schedule State: user-defined tasks (title, type, step target, restricted app lists), schedule templates, and dated schedule occurrences.",
      "Accountability & Overrides: completion timestamps, override records, optional M-Pesa Daraja STK Push payment transaction references and amounts, plus security/override audit logs.",
    ],
  },
  {
    id: "on-device-enforcement",
    title: "Strictly On-Device Storage & Native Inspection",
    summary:
      "OKOA SEM's core blocking and step-detection engine runs natively on your Android phone inside Android services and local Drift SQLite.",
    bullets: [
      "Local Persistence: active schedule snapshots, theme accent preferences, daily planning checkpoints, and sync queues are stored in local Drift SQLite (okoa_sem.sqlite) and Android Keystore-backed FlutterSecureStorage.",
      "Zero Screen or Message Surveillance: Accessibility Service and Usage Access only inspect active foreground package identifiers locally to detect restricted app launches. Screen pixels, passwords, keystrokes, private messages, and web history are never recorded or transmitted.",
      "On-Device Pedometer Processing: hardware step counts (and estimated distance at ~0.762 m/step) are processed natively to verify movement goals and temporary 20-second unlock leases.",
    ],
  },
  {
    id: "retention-and-controls",
    title: "Data Retention & Your Account Controls",
    summary:
      "Documented operational retention schedules and user lifecycle actions available inside the OKOA SEM app:",
    bullets: [
      "Session Control: refresh token sessions last 7 days and can be inspected or individually revoked via active session management.",
      "Documented Cleanup Policy: operational architecture documentation (Privacy & Retention policy) targets 14-day cleanup of revoked/expired tokens, 90-day rolling pruning for dated occurrences and security audit logs, and 30-day hard deletion of soft-deleted task templates.",
      "Account Deletion: Settings → Account & Data Privacy provides a permanent Delete Account action that revokes active sessions and deletes associated cloud records.",
    ],
  },
] as const;

export const MANIFEST_REVIEW_DISCLOSURE = {
  title: "Pre-Release Permission Audit Note (Location Manifest Declaration)",
  description:
    "Engineering review note grounded in current repository source inspection: OKOA SEM's privacy architecture documents zero collection or transmission of GPS coordinates or spatial location telemetry. However, the current AndroidManifest.xml still declares ACCESS_COARSE_LOCATION and ACCESS_FINE_LOCATION permissions alongside system enforcement permissions. Before general public distribution, this manifest declaration is flagged for engineering/privacy review to verify or remove unused location declarations.",
} as const;
