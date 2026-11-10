export interface WorkflowStep {
  stepNumber: string;
  title: string;
  description: string;
}

export const QUICK_HOW_IT_WORKS: readonly WorkflowStep[] = [
  {
    stepNumber: "01",
    title: "Download & Install the Official APK",
    description:
      "Get the official OKOA SEM package on Android 7.0+ and grant permission for your browser or file manager to install it.",
  },
  {
    stepNumber: "02",
    title: "Create Your Account & Grant Focus Permissions",
    description:
      "Sign up with your email, then follow the in-app Permission Education screen to enable Accessibility, Usage Access, Display Over Apps, and battery exemption.",
  },
  {
    stepNumber: "03",
    title: "Schedule Study, App-Blocking, or Movement Tasks",
    description:
      "Create one-time or weekly recurring sessions choosing pure Time, strict Application blocking, Movement goals, or Movement-gated app access.",
  },
  {
    stepNumber: "04",
    title: "Execute with On-Device Accountability",
    description:
      "Follow your daily Agenda, overcome distractions guarded by the Restriction Wall, or walk to hit step targets before sessions unlock.",
  },
] as const;

export const BEGINNER_WALKTHROUGH_STEPS: readonly WorkflowStep[] = [
  {
    stepNumber: "01",
    title: "Download the Official Android APK",
    description:
      "Visit the OKOA SEM Download page on your phone, confirm the release version and SHA-256 verification metadata when provided, and download the signed APK file.",
  },
  {
    stepNumber: "02",
    title: "Approve Unknown-App Install Source",
    description:
      "When Android asks before installing an APK downloaded outside Google Play, open the prompt's Settings shortcut and allow installs only for your chosen browser or file manager.",
  },
  {
    stepNumber: "03",
    title: "Register or Sign In",
    description:
      "Complete the short Spatial Dark onboarding tour, pick your accent glow if you like, and create your OKOA SEM account so tasks and overrides can sync securely.",
  },
  {
    stepNumber: "04",
    title: "Complete Guided Android Permission Setup",
    description:
      "Open the Permissions setup cards inside OKOA SEM and turn on Accessibility Service, Usage Access, Display Over Other Apps, Physical Activity (steps), and Unrestricted Battery.",
  },
  {
    stepNumber: "05",
    title: "Add Daily Tasks & Recurring Schedules",
    description:
      "Create reusable task definitions (such as Study Block, Phone-Free Lecture, or Morning Walk), pick which apps to restrict, and assign one-time or weekly recurring times.",
  },
  {
    stepNumber: "06",
    title: "Hit Focus Targets, Walk Goals, or Complete Commitments",
    description:
      "During active windows, Focus View tracks remaining time or live steps. Attempting to open a blocked app triggers the full-screen Restriction Wall until completion or an eligible resolution.",
  },
] as const;

export interface AndroidPermissionGuide {
  id: string;
  name: string;
  androidSettingLabel: string;
  requiredFor: string;
  privacyNote: string;
}

export const ANDROID_PERMISSION_GUIDES: readonly AndroidPermissionGuide[] = [
  {
    id: "accessibility",
    name: "Accessibility Service",
    androidSettingLabel: "Accessibility → OKOA SEM",
    requiredFor:
      "Real-time detection of restricted foreground apps and immediately launching the Restriction Wall during active tasks.",
    privacyNote:
      "Strictly reads active foreground package transitions locally on-device; never captures keystrokes, screen contents, messages, or passwords.",
  },
  {
    id: "usage-stats",
    name: "Usage Access Monitoring",
    androidSettingLabel: "Usage Access → OKOA SEM",
    requiredFor:
      "Autonomous foreground package verification from the background enforcement service without USB or developer tools.",
    privacyNote:
      "Evaluated strictly on-device by native Kotlin enforcement services; no browsing or per-app usage history is uploaded.",
  },
  {
    id: "overlay",
    name: "Display Over Other Apps",
    androidSettingLabel: "Appear on Top / Display Over Apps",
    requiredFor:
      "Rendering the full-screen Restriction Wall immediately on top of blocked apps when enforcement is active.",
    privacyNote:
      "Used only to present the OKOA SEM Restriction Wall when you launch a restricted app during an active session.",
  },
  {
    id: "battery",
    name: "Unrestricted Background Running",
    androidSettingLabel: "Battery Optimization → Unrestricted",
    requiredFor:
      "Preventing Android OEM power savers (such as XOS, MIUI, or One UI) from killing the foreground focus guard when locked.",
    privacyNote:
      "Keeps scheduled alarm triggers, movement leases, and app enforcement reliable until your scheduled window ends.",
  },
  {
    id: "activity",
    name: "Physical Activity & Sensors",
    androidSettingLabel: "Physical Activity Permission",
    requiredFor:
      "Reading Android's hardware step counter and step detector during Movement tasks and Movement + Restricted Apps sessions.",
    privacyNote:
      "Evaluates step cadence locally to compute distance (~0.762 m/step) and 20-second movement unlock leases.",
  },
  {
    id: "notifications",
    name: "Notifications & Exact Alarms",
    androidSettingLabel: "Notifications & Alarms/Reminders",
    requiredFor:
      "Keeping the mandatory foreground enforcement notification visible and firing scheduled study windows precisely on time.",
    privacyNote:
      "Delivers local schedule alerts and active enforcement status without advertising push messages.",
  },
] as const;

export interface InstallStep {
  number: string;
  title: string;
  detail: string;
  tip?: string;
}

export const APK_INSTALL_STEPS: readonly InstallStep[] = [
  {
    number: "1",
    title: "Download the APK on your Android phone",
    detail:
      "Tap the Download APK button on this page using Chrome or another Android browser to save the `.apk` installer to your Downloads folder.",
  },
  {
    number: "2",
    title: "Verify SHA-256 checksum (optional, recommended)",
    detail:
      "When a published release includes a SHA-256 fingerprint above, compare it with the downloaded file before tapping Install to confirm file integrity.",
  },
  {
    number: "3",
    title: "Allow unknown-app installation for your browser only",
    detail:
      'Open the downloaded APK. If Android blocks it, tap "Settings" on the prompt and enable "Allow from this source" solely for your browser or Files app.',
    tip: "Do not disable Google Play Protect or enable unknown sources globally across unrelated apps.",
  },
  {
    number: "4",
    title: "Tap Install and wait for confirmation",
    detail:
      'Android verifies the signature of package ID "com.okoasem.mobile" and installs OKOA SEM alongside your existing apps.',
  },
  {
    number: "5",
    title: "Open OKOA SEM and follow permission onboarding",
    detail:
      "Launch OKOA SEM, create or sign into your account, and complete the guided Permission Education steps so focus enforcement operates reliably.",
  },
] as const;

export interface FaqItem {
  id: string;
  category: "Installation" | "Permissions & OEMs" | "Movement & Enforcement" | "Account & Overrides";
  question: string;
  answer: string;
}

export const SUPPORT_FAQS: readonly FaqItem[] = [
  {
    id: "why-not-play-store",
    category: "Installation",
    question: "Why does OKOA SEM distribute an Android APK directly here?",
    answer:
      "OKOA SEM relies on specialized native Android enforcement permissions (Accessibility Service, Usage Access, Display Over Apps, and battery exemption) tuned closely for student study accountability. Distributing the official signed APK here lets you install verified builds directly.",
  },
  {
    id: "allow-unknown-apps",
    category: "Installation",
    question: "Is it safe to enable 'Install unknown apps'?",
    answer:
      "Yes, when limited strictly to your trusted browser or Android Files app for this installation, and when you verify the release metadata and SHA-256 fingerprint provided on the Download page. Leave global security protections enabled.",
  },
  {
    id: "oem-background-kill",
    category: "Permissions & OEMs",
    question:
      "Why does app blocking or step tracking stop after I lock my phone (Infinix XOS, Tecno, Samsung, Xiaomi)?",
    answer:
      "Many Android OEMs aggressively hibernate background services when the screen turns off. Inside OKOA SEM Settings → Configure Permissions, ensure Unrestricted Background Running (Battery Optimization whitelist) is granted, and pin OKOA SEM in your recent apps if your device OS offers App Lock.",
  },
  {
    id: "movement-not-unlocking",
    category: "Movement & Enforcement",
    question: "How does Movement + Restricted Apps unlock my chosen apps?",
    answer:
      "Simply shaking the phone does not unlock restricted apps. The native enforcement engine requires 12 qualifying steps inside a 15-second sliding window to activate a 20-second movement unlock lease, and automatically re-locks apps when you become stationary. Note that strict Application tasks always override movement unlock leases.",
  },
  {
    id: "step-sensor-missing",
    category: "Movement & Enforcement",
    question: "Does every Android phone support step counting?",
    answer:
      "Movement tasks rely on your phone's hardware step counter or step detector sensor alongside Android's Physical Activity permission. Older or stripped-down hardware lacking hardware step sensors cannot accurately track background steps.",
  },
  {
    id: "mpesa-override",
    category: "Account & Overrides",
    question: "How do M-Pesa paid overrides work?",
    answer:
      "If you need to unlock or reschedule an active strict occurrence beyond free daily emergency limits, OKOA SEM can send a Safaricom M-Pesa Daraja STK Push prompt (default KES 20, capped at 3 paid overrides per task) offering full release or partial rescheduling once Safaricom confirms the payment.",
  },
  {
    id: "offline-behavior",
    category: "Account & Overrides",
    question: "Does enforcement still run if I turn off Wi-Fi or mobile data?",
    answer:
      "Yes. Schedules, task rules, step enforcement, and app restrictions are stored locally in encrypted preferences / Drift SQLite so enforcement runs reliably even completely offline. Updates sync with the API once connectivity returns.",
  },
] as const;
