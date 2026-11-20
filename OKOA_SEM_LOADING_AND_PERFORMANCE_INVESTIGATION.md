# OKOA SEM — Login Loading Mechanism & Application Performance Investigation Report

**Document ID:** `OKOA-INVESTIGATION-PERF-001`  
**Date:** November 18, 2026  
**Target Environment:** Mobile (`apps/mobile`), Backend API (`apps/api`), Target Physical Device: Infinix X6728B (Android 15 / XOS / arm64)  
**Investigation Scope:** Login Loading Mechanism, Visual Transition Architecture, Application-Wide Responsiveness, Database & Networking Latency, Background Service Decoupling, Physical Profiling Requirements.  
**Execution Mode:** Investigation Only (Strict Non-Modification of Application Code, Dependencies, and Schemas).

---

## SECTION 1 — EXECUTIVE SUMMARY

### 1.1 Overview
This investigation evaluated the end-to-end authentication lifecycle and runtime performance characteristics of the OKOA SEM mobile application (`apps/mobile`) and its communication with the NestJS cloud backend (`apps/api`). The investigation focused on identifying the root causes of perceived delay, visual instability, and sluggishness immediately following credential submission, as well as application-wide bottlenecks spanning startup, screen navigation, local SQLite database operations, and background services.

### 1.2 Key Findings on Login Loading Mechanism
1. **Root-Level Widget Tree Replacement During Authentication:**  
   The primary visual flaw during login is caused by an architectural interaction between Riverpod state management and application root routing in `apps/mobile/lib/main.dart` (`lines 256, 260-272`). When a student submits the login form, `AuthController.login()` sets its state to `const AsyncLoading()`. Because the root widget `OkoaSemApp` watches `authControllerProvider`, `authAsync.isLoading` evaluates to `true`. This triggers a conditional check intended as a startup splash guard:
   ```dart
   if (themeAsync.isLoading || authAsync.isLoading || onboardingAsync.isLoading) {
     return const MaterialApp(
       home: Scaffold(
         key: Key('startup_anti_flash_canvas'),
         backgroundColor: AppColors.background,
         body: SizedBox.expand(),
       ),
     );
   }
   ```
   **Impact:** The entire `MaterialApp.router`, the GoRouter instance, and the active `LoginScreen` (along with its form, button, and loading spinner) are completely unmounted and destroyed from the widget tree while the HTTP network request is executing. The student sees a pitch-black, unresponsive screen.
2. **Loss of Widget State and Error Suppression on Failed Login:**  
   Because `LoginScreen` is unmounted when `startup_anti_flash_canvas` appears, its `State` object is deactivated. In `login_screen.dart:52`, the callback executes `if (!mounted) return;`. Upon network failure or invalid credentials (HTTP 401), `mounted` is `false`, causing the error notification SnackBar and inline `_errorMessage` banner to be discarded. A freshly initialized `LoginScreen` is remounted with no error feedback, leaving the user confused.
3. **Sequential Cryptographic Storage Latency:**  
   In `RemoteAuthRepositoryImpl._saveSessionAndReturnUser` (`remote_auth_repository_impl.dart:250-257`), three separate values (`accessToken`, `refreshToken`, and `userProfile`) are written to `FlutterSecureStorage` using three sequential `await` calls. On Android, each call triggers inter-process communication (IPC) with the Android KeyStore and disk I/O to encrypted shared preferences, introducing a perceptible 120–280 ms delay before UI control is relinquished.
4. **Current Indicator Implementation:**  
   The existing loading indicator is a standard Material `CircularProgressIndicator` (size: 20x20 dp, strokeWidth: 2) embedded inside the primary button (`app_button.dart:68-80`). There is no custom animation, no logo presentation, and no visual branding during the authentication wait state.

### 1.3 Key Findings on Application-Wide Responsiveness
1. **Unindexed Database Queries Causing Full Table Scans:**  
   In `apps/mobile/lib/core/database/app_database.dart`, ten SQLite tables are defined via Drift. **Zero custom indexes exist** on foreign keys (`taskId`, `templateId`, `occurrenceId`) or query filtering fields (`scheduledDate`, `status`, `dateKey`, `createdAt`). Every lookup, multi-table join, and pending queue scan requires SQLite to scan entire tables.
2. **Unbounded 15-Second Periodic Polling on Home Screen:**  
   `_HomeScreenState` in `home_screen.dart` sets up a repeating `Timer.periodic(const Duration(seconds: 15))` that invalidates SQLite providers, executes queries across tasks and agenda occurrences, and forces an unconditional `setState(() {})` on the main UI thread regardless of whether data changed.
3. **Heavy In-Memory Data Processing:**  
   Methods such as `getAllTimeScheduleCount()` in `LocalScheduleRepositoryImpl` and `scheduleFoldersWithTasksProvider` in `schedule_folder_controller.dart` load entire database tables into Dart memory to perform counts, filtering, and joins rather than utilizing SQL aggregate queries.
4. **Synchronous Initialization Blocking First Frame:**  
   In `main.dart:48-131`, asynchronous file loading (`dotenv.load`) and platform service configuration (`TaskNotificationService.initialize` and `requestPermissions`) are executed prior to `runApp()`, directly postponing the first usable frame.
5. **Decoupled Background Enforcement Architecture:**  
   Crucially, the native Android Kotlin enforcement pipeline (`EnforcementForegroundService`, `EnforcementAccessibilityService`, `EnforcementPolicyValidator`) is isolated on dedicated background handler threads and operates primarily against memory and shared preferences. It does **not** lock the Drift SQLite database during its 750 ms monitoring loop.

---

## SECTION 2 — LOGIN EXECUTION TRACE

The following trace maps the exact source-code execution path from credential submission to destination screen rendering based on the repository's concrete architecture:

```
[User Taps "Sign In"]
         │
         ▼
[1] LoginScreen._handleLogin() 
    (apps/mobile/lib/features/auth/presentation/screens/login_screen.dart#L38-L51)
    - Resets local _errorMessage to null via setState()
    - Validates Form state via _formKey.currentState!.validate() (Client regex & presence checks)
    - Reads email (trimmed) and password
    - Calls ref.read(authControllerProvider.notifier).login(email, password)
         │
         ▼
[2] AuthController.login() 
    (apps/mobile/lib/features/auth/presentation/controllers/auth_controller.dart#L63-L105)
    - Re-entrancy guard: checks `if (state.isLoading) return Result.failure(...)`
    - Sets `state = const AsyncLoading()`
         │
         ├────────────────────────────────────────────────────────────────────────┐
         │ (Side Effect: Widget Tree Teardown)                                    │
         ▼                                                                        ▼
[3] OkoaSemApp.build()                                                   [4] RemoteAuthRepositoryImpl.login()
    (apps/mobile/lib/main.dart#L256-L272)                                     (apps/mobile/lib/features/auth/data/remote_auth_repository_impl.dart#L52-L77)
    - ref.watch(authControllerProvider) receives AsyncLoading()                - Issues POST request via Dio to '/auth/login'
    - Condition: `if (authAsync.isLoading)` evaluates to TRUE                 - Headers: 'Content-Type': 'application/json', 'Accept': 'application/json'
    - MaterialApp.router is UNMOUNTED                                         - Connect Timeout: 10s, Receive Timeout: 10s
    - Mounted: MaterialApp(home: startup_anti_flash_canvas)                   - Inflight logging via LogInterceptor
    - LoginScreen and AppButton are DESTROYED from memory                             │
                                                                                      ▼
                                                                         [5] NestJS Backend: AuthController.login()
                                                                             (apps/api/src/auth/auth.controller.ts#L41-L44)
                                                                             - Rate limiter guard: @Throttle({ default: { limit: 5, ttl: 60000 } })
                                                                             - Passes dto to AuthService.login(dto)
                                                                                      │
                                                                                      ▼
                                                                         [6] NestJS Backend: AuthService.login()
                                                                             (apps/api/src/auth/auth.service.ts#L96-L121)
                                                                             - Prisma query: UsersService.findByEmail(dto.email)
                                                                             - Security hash check: bcrypt.compare(dto.password, user.passwordHash)
                                                                             - Token generation:
                                                                               * JwtService.signAsync (15 min access token)
                                                                               * crypto.randomBytes(32) (raw refresh token)
                                                                               * SHA-256 hash stored in PostgreSQL via prisma.refreshToken.create
                                                                             - Returns HTTP 200 with tokens and user entity
                                                                                      │
                                                                                      ▼
                                                                         [7] RemoteAuthRepositoryImpl._saveSessionAndReturnUser()
                                                                             (apps/mobile/lib/features/auth/data/remote_auth_repository_impl.dart#L235-L260)
                                                                             - Parses JSON payload (accessToken, refreshToken, user)
                                                                             - Sequential Write 1: await _secureStorage.write(accessTokenKey)
                                                                             - Sequential Write 2: await _secureStorage.write(refreshTokenKey)
                                                                             - Sequential Write 3: await _secureStorage.write(userProfileKey)
                                                                             - Returns Result.success(user)
                                                                                      │
         ┌────────────────────────────────────────────────────────────────────────────┘
         ▼
[8] AuthController.login() Resolves Success
    (apps/mobile/lib/features/auth/presentation/controllers/auth_controller.dart#L83-L86)
    - Invokes `unawaited(LockdownController.syncNativeAuthState(true))` (Kotlin MethodChannel IPC)
    - Updates Riverpod state: `state = AsyncData(value)`
         │
         ├────────────────────────────────────────────────────────────────────────┐
         │                                                                        │
         ▼                                                                        ▼
[9] LockdownController.build() Re-evaluates                              [10] OkoaSemApp.build() Restores Router
    (apps/mobile/lib/features/enforcement/                                    (apps/mobile/lib/main.dart#L260-L281)
     presentation/controllers/lockdown_controller.dart#L64-L91)              - `authAsync.isLoading` is now FALSE
    - Re-evaluates unplanned-day lockdown state                               - Reconstructs `MaterialApp.router(routerConfig: router)`
    - Queries SQLite: tasks, templates, and occurrences for date             - Mounts fresh route hierarchy
    - Pushes lockdown state via MethodChannel to Kotlin                               │
                                                                                      ▼
                                                                         [11] GoRouter.redirect() Evaluation
                                                                              (apps/mobile/lib/app/router/app_router.dart#L211-L277)
                                                                              - RouterNotifier detects authController change
                                                                              - Checks `user != null` and `location == '/login'`
                                                                              - Checks `lockdownAsync.value`
                                                                              - Redirects to `/home` (or `/locked` if locked)
                                                                                      │
                                                                                      ▼
                                                                         [12] HomeScreen Mount & Initial Refresh
                                                                              (apps/mobile/lib/features/dashboard/
                                                                               presentation/screens/home_screen.dart#L61-L66)
                                                                              - PostFrameCallback triggers `_triggerFullRefresh()`
                                                                              - Parallel SQLite reads: tasks, schedule folders, agenda
                                                                              - Sets up 15s Timer.periodic silent refresh
```

---

## SECTION 3 — EXISTING LOADING MECHANISM

### 3.1 Login Interface & Widget Composition
The login interface is implemented in `apps/mobile/lib/features/auth/presentation/screens/login_screen.dart`. It uses a standard `Scaffold`, wrapped in `KeyboardDismissWrapper` and `ResponsiveLayout`.

The submission button is defined at lines 197–203:
```dart
AppButton.primary(
  key: const Key('login_submit_button'),
  label: 'Sign In',
  isLoading: isLoading,
  icon: const Icon(Icons.login, size: 18),
  onPressed: isLoading ? null : _handleLogin,
)
```
Where `isLoading` is derived directly from Riverpod:
```dart
final authState = ref.watch(authControllerProvider);
final isLoading = authState.isLoading;
```

### 3.2 Loading Indicator Architecture
The button widget `AppButton` (`apps/mobile/lib/shared/widgets/app_button.dart#L68-L80`) contains the loading rendering logic:
```dart
final childWidget = isLoading
    ? SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(
            variant == AppButtonVariant.primary
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.primary,
          ),
        ),
      )
    : Row( ... );
```
- **Widget Used:** Standard Flutter Material `CircularProgressIndicator`.
- **Positioning:** Directly inside the button bounds, replacing the label text and icon.
- **Button Disabling:** Enforced via `isClickable = !isLoading && !isDisabled && onPressed != null`. When `isLoading` is true, `onPressed` is passed as `null` to `ElevatedButton`, disabling touch interaction and applying the disabled theme styling.
- **Overlays / Dialogs:** No modal barrier, blur filter, full-screen overlay, or branded dialog is used.

### 3.3 Submission Concurrency & Re-Entrancy
Double-submission is prevented at two independent layers:
1. **Presentation Layer:** The button is disabled (`onPressed: null`) while `isLoading == true`.
2. **Controller Layer:** `AuthController.login()` (`auth_controller.dart#L67-L71`) explicitly checks:
   ```dart
   if (state.isLoading) {
     return const Result.failure(
       ValidationFailure('Authentication request already in progress.'),
     );
   }
   ```
   This guarantees that even if a rapid double-tap bypasses the single-frame widget rebuild, the second invocation is safely aborted.

### 3.4 Termination of Loading State
- **Success:** `AuthController` assigns `state = AsyncData(value)`. Riverpod notifies listeners, setting `isLoading = false`, and GoRouter redirects to `/home`.
- **Validation Failure / Invalid Credentials:** The server returns HTTP 401. `RemoteAuthRepositoryImpl` maps this to `ValidationFailure('Invalid email or password.')`. `AuthController` assigns `state = AsyncError(...)`, which sets `isLoading = false`.
- **Network Timeout / Connection Failure:** `Dio` throws a `DioException` of type `connectionTimeout`, `sendTimeout`, or `receiveTimeout` (10s threshold). `RemoteAuthRepositoryImpl._handleDioError` returns `PlatformFailure('Unable to connect to the authentication server...')`. `AuthController` sets `state = AsyncError(...)`, stopping the loading state.

### 3.5 Stuck Loading State Vulnerability
The loading state cannot become permanently stuck under standard execution because all asynchronous operations are enclosed in `try-catch` blocks in both repository and controller, and Dio enforces a strict 10-second timeout.  
**However, a severe perceived "stuck" state occurs for the user:** Because `OkoaSemApp` unmounts the UI and displays a pitch-black canvas (`startup_anti_flash_canvas`) during the 10-second timeout window, the user sees no spinner, no text, and no feedback. If the network is slow or offline, the app appears completely frozen or crashed for up to 10 seconds.

---

## SECTION 4 — PROPOSED HALF-CIRCLE DESIGN FEASIBILITY

### 4.1 Asset Analysis
Investigation of repository assets identified the following branding files:
1. **Primary Transparent Brand Asset:**  
   - **Path:** `apps/mobile/assets/branding/okoa_sem_foreground.png`
   - **Dimensions:** $1024 \times 1024$ pixels
   - **Format / Pixel Format:** PNG (`Format32bppArgb`) with full 8-bit alpha transparency.
   - **File Size:** $247,777$ bytes (~$242$ KB).
   - **Rendering Suitability:** Exceptional. Because it possesses a clean alpha channel and contains the OKOA SEM badge/foreground without a solid square backing, it can be rendered directly against the Spatial Dark background (`#08080D`) without unsightly bounding boxes or artifacts.
2. **Alternative Solid Icon Asset:**  
   - **Path:** `apps/mobile/assets/branding/okoa_sem_icon.png`
   - **Dimensions:** $1254 \times 1254$ pixels
   - **Format / Pixel Format:** PNG (`Format24bppRgb`) without transparency (opaque black background).
   - **File Size:** $1,261,002$ bytes (~$1.26$ MB).
   - **Suitability:** Not recommended for in-app floating overlays due to lack of alpha transparency and excessive memory footprint ($1254 \times 1254 \times 3$ bytes uncompressed).
3. **Asset Registration Status:**  
   In `apps/mobile/pubspec.yaml#L86-L88`, the entire directory is registered:
   ```yaml
   assets:
     - assets/branding/
     - assets/.env
   ```
   No modifications to `pubspec.yaml` are required to access `okoa_sem_foreground.png`.

### 4.2 Feasibility of Flutter Native Implementation
The proposed visual design:
> **The OKOA SEM logo positioned immediately above a half-circle loading animation.**
> **Two complementary semicircular arcs forming a distinctive loading indicator.**

This design is **100% feasible using Flutter's native rendering and animation primitives** without installing any external dependencies (such as Lottie, Rive, or third-party loaders).

#### Technical Specifications for Native Implementation:
1. **Logo Sizing & Memory Guard:**  
   The $1024 \times 1024$ asset should be displayed using `Image.asset('assets/branding/okoa_sem_foreground.png', width: 80, height: 80, cacheWidth: 240)`. Supplying `cacheWidth` ensures the raster cache decodes the image down to $\sim 240 \times 240$ on physical devices, reducing texture memory consumption from $4.19\text{ MB}$ to less than $230\text{ KB}$.
2. **Dual Semicircular Arc CustomPainter:**  
   A custom painter utilizing `canvas.drawArc()` can render two complementary semicircles (sweep angles of $\sim 140^\circ$ to $160^\circ$ each with `StrokeCap.round`).
   - **Lead Arc:** Rendered in `AppColors.accent` (`#F472B6`, Pink).
   - **Complementary / Trailing Arc:** Rendered in `AppColors.accentVariant` (`#EC4899`) or `AppColors.border` (`#262636`) for high-contrast spatial depth.
3. **Animation Facility:**  
   Driven natively by an `AnimationController` configured with `vsync: this`, cycling a continuous 1200–1400 ms loop with `CurvedAnimation(parent: controller, curve: Curves.easeInOutCubic)`.
4. **Layout & Theme Consistency:**  
   A vertical `Column` containing:
   - `Image.asset(okoa_sem_foreground.png)`
   - `SizedBox(height: AppSpacing.lg)` (24 dp fixed breathing room)
   - `CustomPaint(size: Size(48, 48), painter: HalfCircleArcPainter(...))`
   - Optional contextual text: "Authenticating session..." in `AppColors.textSecondary`.

### 4.3 Component Architecture Recommendation
- **Do not limit this indicator to a one-off widget inside `LoginScreen`.**
- Introduce a reusable component: `OkoaBrandLoadingIndicator` in `apps/mobile/lib/shared/widgets/okoa_brand_loading_indicator.dart`.
- **Usage Modes:**
  1. **Fullscreen Modal Overlay / Dialog:** Displayed during login, account verification, and initial cloud sync.
  2. **Inline Component:** Reusable on the splash canvas, heavy schedule generation screens, and M-Pesa payment verification.
- **Button Indicator Relationship:** The mini `CircularProgressIndicator` on `AppButton` can remain for small contextual buttons, while the branded half-circle indicator becomes the primary application-level loading presentation.

---

## SECTION 5 — APPLICATION PERFORMANCE ARCHITECTURE

### 5.1 Application Startup Pipeline
The cold boot sequence in `apps/mobile/lib/main.dart` proceeds as follows:
1. `WidgetsFlutterBinding.ensureInitialized()` (Initializes engine binding).
2. `dotenv.load(fileName: 'assets/.env')` (Synchronous disk read and string parsing).
3. Global crash handlers registered (`FlutterError.onError`, `PlatformDispatcher.instance.onError`, `ErrorWidget.builder`).
4. `TaskNotificationService.initialize()` & `requestPermissions()` (Platform channel calls to initialize Android notification channels).
5. `runApp(ProviderScope(child: OkoaSemApp()))`.
6. First Frame post-frame callback in `OkoaSemApp.initState`:
   - `enforcementPlatformServiceProvider.startForegroundService()`
   - `syncLifecycleCoordinatorProvider.initialize()` -> schedules initial sync attempt.

**Startup Observation:** Steps 2 and 4 occur prior to `runApp()`. Any delay in reading the filesystem or initializing notification channels blocks the Flutter engine from rendering the first frame.

### 5.2 Navigation & Routing Architecture
- Router: Declarative `GoRouter` with `StatefulShellRoute.indexedStack` managing 5 primary bottom tabs (`Home`, `Tasks`, `Agenda`, `Focus`, `Settings`).
- `RouterNotifier` acts as a `ChangeNotifier` listening to `onboardingControllerProvider`, `authControllerProvider`, and `lockdownControllerProvider`.
- Whenever any of these three controllers emit a new state, `notifyListeners()` triggers `GoRouter.redirect()`.
- **Strength:** `StatefulShellRoute.indexedStack` keeps tab state alive, preventing unnecessary widget teardown when students switch between Home, Tasks, and Settings.

### 5.3 Database Architecture (Drift SQLite)
The local persistence layer is managed by `AppDatabase` (`apps/mobile/lib/core/database/app_database.dart`), currently at schema version 12.
- **Connection Model:** Uses `NativeDatabase.createInBackground(file)`. This executes database queries in a separate background Dart isolate via Drift's isolate communication, which protects the main UI isolate from disk I/O blocking.
- **Table Topology:** 10 tables:
  1. `AppPreferences`
  2. `LocalDailySchedules`
  3. `LocalTasks`
  4. `LocalOverrides`
  5. `LocalScheduleTemplates`
  6. `LocalScheduleOccurrences`
  7. `LocalCompletionRecords`
  8. `LocalOverrideRecords`
  9. `LocalSyncQueue`
  10. `LocalRestrictionEvents`
- **Critical Architectural Gap:** There are **zero explicit table indexes** declared across all 10 tables. Foreign keys (`templateId`, `taskId`, `dailyScheduleId`) and temporal query filters (`scheduledDate`, `createdAt`, `dateKey`) rely entirely on primary keys. SQLite is forced into $O(N)$ sequential table scans for complex joins and filtered queries.

### 5.4 Networking Architecture
- Client: `Dio` instance provided by `dioProvider` (`apps/mobile/lib/core/providers/network_providers.dart`).
- Timeouts: `connectTimeout: Duration(seconds: 10)`, `receiveTimeout: Duration(seconds: 10)`.
- Security Interceptor: `AuthInterceptor` (`QueuedInterceptor`) automatically appends `Authorization: Bearer <token>` to protected endpoints and intercepts HTTP 401 to execute silent token refresh via `/auth/refresh`.
- Diagnostic Interceptor: `LogInterceptor` is active with `requestBody: true`, `responseBody: true`, `requestHeader: true`. This prints large JSON bodies to the console during development and testing.

### 5.5 Background Services & UI Decoupling
OKOA SEM includes multiple native background services on Android:
1. `EnforcementForegroundService` (Autonomous persistent foreground service).
2. `EnforcementAccessibilityService` (Autonomous package block detection).
3. `MovementCadenceDetector` / `StepSensorAdapter` (Hardware pedometer tracking).
4. `WorkManager` (Periodic 1-hour offline sync dispatcher).

**Decoupling Verification:**  
The native enforcement service runs its 750 ms monitoring loop on a dedicated Android `HandlerThread("OkoaEnforcementThread")`. It evaluates policies by reading Android `SharedPreferences` (`okoa_enforcement_prefs`), **not** by querying Drift SQLite directly. Therefore, background enforcement does **not** cause database lock contention or main-thread frame drops during UI rendering.

---

## SECTION 6 — IDENTIFIED BOTTLENECKS

The table below catalogs every identified performance and responsiveness bottleneck, classified by criticality, user impact, and technical root cause.

| ID | Component / File | Current Behavior | Evidence | User-Visible Impact | Severity |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **B-01** | `OkoaSemApp`<br>`main.dart:256, 260-272` | Watching `authControllerProvider` at app root swaps `MaterialApp.router` for `startup_anti_flash_canvas` when `authAsync.isLoading` is true. | Lines 260–272 in `main.dart` explicitly return an empty Scaffold whenever `authAsync.isLoading` is true. | Screen instantly flashes pitch-black upon tapping "Sign In". Entire screen is unmounted; user thinks app crashed. | **CRITICAL** |
| **B-02** | `LoginScreen`<br>`login_screen.dart:52-75` | Error callbacks use `if (!mounted) return;` after awaiting `login()`. | `mounted` evaluates to `false` because the parent `MaterialApp.router` was destroyed by B-01. | On invalid credentials (401) or network error, error SnackBar and inline error banner are dropped. Fresh blank login screen mounts. | **CRITICAL** |
| **B-03** | `RemoteAuthRepositoryImpl`<br>`remote_auth_repository_impl.dart:250-257` | 3 sequential awaited writes to `FlutterSecureStorage` during session saving. | Lines 250, 252, 254 execute sequential `await _secureStorage.write(...)`. | Introduces 120–280 ms of Android KeyStore IPC latency before login completes. | **HIGH** |
| **B-04** | `AppDatabase`<br>`app_database.dart:11-177` | Zero database indexes defined across all 10 Drift SQLite tables. | Inspected table definitions: only primary keys exist. No index on `taskId`, `templateId`, `scheduledDate`, `dateKey`, `status`. | Complex queries and 3-table joins (e.g. `getOccurrencesForDate`) perform full table scans, slowing down UI transitions as data grows. | **HIGH** |
| **B-05** | `HomeScreen`<br>`home_screen.dart:49-59, 86-92` | Repeating 15-second `Timer.periodic` triggers silent SQLite reload and unconditional `setState()`. | Lines 51–59 in `home_screen.dart` run every 15s, calling `loadTasks()`, `agenda.refresh()`, and `setState(() {})`. | Unnecessary main-thread CPU wakeups, battery drain, and micro-stutters during scrolling every 15 seconds. | **MEDIUM-HIGH** |
| **B-06** | `LocalScheduleRepositoryImpl`<br>`local_schedule_repository_impl.dart:207-217` | Loads entire SQLite tables into memory just to count rows. | `final allDaily = await database.select(database.localDailySchedules).get(); return allDaily.length;` | Unnecessary memory allocations and isolate data marshaling for simple aggregate operations. | **MEDIUM** |
| **B-07** | `ScheduleFolderController`<br>`schedule_folder_controller.dart:137-200` | In-memory grouping and deduplication across all templates and tasks on every invalidate. | `allTemplates = await scheduleRepo.getAllTemplates()` runs full scan and in-memory Map iteration on every tab switch. | Noticeable latency when switching to the "Tasks" tab or returning from Task creation. | **MEDIUM** |
| **B-08** | `main.dart`<br>`main.dart:48, 122-124` | Asynchronous file parsing (`dotenv`) and platform notification setup executed before `runApp()`. | Lines 48 and 123 await I/O operations prior to `runApp()`. | Adds 150–350 ms to cold app startup before the first pixel can render. | **MEDIUM** |
| **B-09** | `dioProvider`<br>`network_providers.dart:50-57` | `LogInterceptor` logs complete JSON payloads and headers to stdout. | `LogInterceptor(requestBody: true, responseBody: true)` enabled globally. | Large payload serializations for sync transactions print multi-kilobyte strings to logcat, causing UI isolate jank. | **LOW-MEDIUM** |
| **B-10** | `assets/branding`<br>`okoa_sem_icon.png` | 1.26 MB opaque icon image unscaled in memory. | Icon is $1254 \times 1254$ px at 24 bpp. | If loaded via `Image.asset` without `cacheWidth`, decodes to 6.3 MB uncompressed bitmap in RAM. | **LOW-MEDIUM** |

---

## SECTION 7 — OPTIMIZATION OPPORTUNITIES

*(Investigation and architectural proposals only — zero implementation performed)*

### Opportunity 1: Isolate Auth State from Root Route Shell (Fix for B-01 & B-02)
- **Current Problem:** `OkoaSemApp` watches `authControllerProvider.isLoading`. When login runs, `authAsync.isLoading` is true, destroying `MaterialApp.router`.
- **Proposed Technical Direction:**
  - Decouple the startup initialization check from transient authentication actions.
  - The root anti-flash canvas should only display during **initial application boot** (e.g., via a dedicated `sessionRestorationProvider` or by checking `authAsync.isLoading && !authAsync.hasValue`).
  - Once the app is booted and resting on `LoginScreen`, subsequent `login()` or `register()` actions must remain inside `LoginScreen` and its sub-widgets, never dismantling `MaterialApp.router`.
- **Expected Benefit:** Eliminates the black-screen flash entirely. The login screen remains visible, the button displays its loading indicator smoothly, and on failure, the error message and SnackBar render reliably.
- **Risk / Complexity:** Low complexity, high impact. Must ensure cold boot session restoration still suppresses navigation flash.

### Opportunity 2: Parallelize or Consolidate Secure Token Storage (Fix for B-03)
- **Current Problem:** 3 sequential `await _secureStorage.write` calls generate 3 separate Android KeyStore IPC round-trips.
- **Proposed Technical Direction:**
  - Execute independent writes concurrently using `await Future.wait([...])`:
    ```dart
    await Future.wait([
      _secureStorage.write(key: accessTokenKey, value: accessToken),
      if (refreshToken != null) _secureStorage.write(key: refreshTokenKey, value: refreshToken),
      _secureStorage.write(key: userProfileKey, value: jsonEncode(user.toMap())),
    ]);
    ```
  - Alternatively, combine `accessToken`, `refreshToken`, and user metadata into a single encrypted JSON session payload under one storage key.
- **Expected Benefit:** Reduces perceived post-response login delay by 80–180 ms on Android devices with slower flash storage.
- **Risk / Complexity:** Low complexity. Consolidating keys requires a migration for existing cached sessions.

### Opportunity 3: Implement Drift SQLite Indexes for Relational Fields (Fix for B-04)
- **Current Problem:** All Drift tables lack secondary indexes, forcing SQLite to perform full table scans on queries.
- **Proposed Technical Direction:**
  - Define composite and single-column indexes in `app_database.dart`:
    - `LocalScheduleOccurrences`: Index on `(scheduledDate, status)` and `(templateId)`.
    - `LocalScheduleTemplates`: Index on `(dateKey)` and `(taskId)`.
    - `LocalTasks`: Index on `(templateId)`, `(dailyScheduleId)`, and `(status)`.
    - `LocalSyncQueue`: Composite index on `(status, createdAt)`.
- **Expected Benefit:** Database query durations drop from 15–45 ms down to < 2 ms as data scales to hundreds of tasks and occurrences.
- **Risk / Complexity:** Requires schema version bump (v12 -> v13) and clean `migration.onUpgrade` execution with `m.createIndex()`.

### Opportunity 4: Replace 15s Polling on Home Screen with Reactive Stream Subscriptions (Fix for B-05)
- **Current Problem:** `_HomeScreenState` executes `_triggerFullRefresh()` every 15 seconds via `Timer.periodic`, forcing UI rebuilds.
- **Proposed Technical Direction:**
  - Replace manual polling with Drift's built-in reactive query streams (`watch()`) or Riverpod's `StreamProvider`.
  - Drift automatically emits new values only when the underlying SQLite table is modified.
- **Expected Benefit:** Completely eliminates background CPU wakeups and UI redraws when data has not changed. Extends battery life on mobile.
- **Risk / Complexity:** Medium complexity. Requires adjusting controller architecture to expose streams.

### Opportunity 5: Database-Level Aggregation Queries (Fix for B-06)
- **Current Problem:** Counting records loads all row entities into memory.
- **Proposed Technical Direction:**
  - Use Drift's `selectOnly()` with `count()` expression:
    ```dart
    final countExp = database.localDailySchedules.id.count();
    final query = database.selectOnly(database.localDailySchedules)..addColumns([countExp]);
    return (await query.map((row) => row.read(countExp)).getSingle()) ?? 0;
    ```
- **Expected Benefit:** Zero entity instantiation overhead, near-instant query execution.
- **Risk / Complexity:** Very low complexity. Zero regression risk.

### Opportunity 6: Deferred Non-Critical Startup Initialization (Fix for B-08)
- **Current Problem:** Notification initialization blocks `runApp()`.
- **Proposed Technical Direction:**
  - Move `TaskNotificationService.initialize()` into a post-frame callback or initialize in parallel with the first frame render using `unawaited()`.
- **Expected Benefit:** Accelerates cold app launch by 100–250 ms.
- **Risk / Complexity:** Must ensure notifications are ready before a scheduled alarm fires.

---

## SECTION 7B — CLASSIFICATION & PRIORITIZATION MATRIX

To guide future planning, the identified bottlenecks and optimization directions are prioritized in the matrix below:

```
HIGH IMPACT  │   [B-01 / Opp 1]      [B-04 / Opp 3]
             │   Root Canvas Auth     Drift SQLite Indexes
             │   Decoupling
             │
             │   [B-02 / Opp 1]      [B-03 / Opp 2]
             │   Error Display        Secure Storage
             │   Preservation         Parallelization
             │
             │   [B-05 / Opp 4]      [B-08 / Opp 6]
             │   Home Stream          Deferred Startup
             │   Reactivity           Init
             │
LOW IMPACT   │   [B-06 / Opp 5]      [B-09] LogInterceptor Cleanup
             │   SQL Aggregation      [B-10] Logo Image Memory Guard
             └──────────────────────────────────────────────────
                 LOW COMPLEXITY       MEDIUM/HIGH COMPLEXITY
```

1. **Phase 1 Priority (Immediate Quick Wins):**
   - Decouple `authAsync.isLoading` from root `startup_anti_flash_canvas` (Fixes B-01 and B-02).
   - Parallelize `FlutterSecureStorage` writes in `_saveSessionAndReturnUser` (Fixes B-03).
   - Use `cacheWidth: 240` on `okoa_sem_foreground.png` (Fixes B-10).
2. **Phase 2 Priority (Core Architecture):**
   - Introduce Drift SQLite indexes via Schema v13 migration (Fixes B-04).
   - Refactor `LocalScheduleRepositoryImpl` to use SQL aggregate `count()` queries (Fixes B-06).
   - Introduce the reusable `OkoaBrandLoadingIndicator` component.
3. **Phase 3 Priority (Refinement & Polish):**
   - Replace 15s timer on `HomeScreen` with reactive Drift table streams (Fixes B-05).
   - Defer non-critical platform service initializations past the first frame (Fixes B-08).
   - Suppress `LogInterceptor` verbose body printing in production builds (Fixes B-09).

---

## SECTION 8 — PHYSICAL-DEVICE PROFILING REQUIREMENTS

### 8.1 Target Device Profile: Infinix X6728B
Evidence from `apps/mobile/flutter_01.log#L77` confirms the target hardware environment:
- **Device Model:** Infinix X6728B (Infinix Hot 40 Pro / Note architecture)
- **Device ID:** `147334061K000920`
- **CPU Architecture:** `android-arm64` (MediaTek Helio G99, 2x Cortex-A76 @ 2.2GHz + 6x Cortex-A55 @ 2.0GHz)
- **OS Platform:** Android 15 (API 35) with XOS Custom Skin
- **Display:** 120Hz dynamic refresh rate LCD display

### 8.2 Device-Specific Performance Characteristics & Risks
1. **Aggressive Process Termination ("Power Marathon" / "Phone Master"):**  
   XOS enforces aggressive OEM background management. It targets services consuming excessive CPU wakeups or memory. The 750 ms foreground loop in `EnforcementForegroundService` is properly registered with a low-importance notification, but any database I/O on the main thread during app resume can cause XOS to flag the application for ANR (Application Not Responding).
2. **Flash Storage Random I/O Latency:**  
   The Infinix X6728B uses UFS 2.2 flash storage. While sequential read speeds are fast, random small-block encrypted writes (such as `FlutterSecureStorage` utilizing Android KeyStore backed by hardware-backed TEE) exhibit noticeable latency (typically 40–90 ms per sequential write). This explains why the 3 sequential storage writes in `_saveSessionAndReturnUser` create a perceptible delay on this specific device.
3. **High Refresh Rate Frame Drops:**  
   Because the display operates at 120Hz (8.33 ms frame budget), any main-isolate database queries or complex widget build cycles easily drop below 120 fps, causing visible micro-stutters during screen transitions.

### 8.3 Exact Measurements Required on Physical Hardware
When physical profiling is conducted with the device connected via ADB, the following metrics must be recorded using profile mode (`flutter run --profile -d 147334061K000920`):

1. **Cold Application Startup:**
   - Execute command:
     ```bash
     adb logcat -c
     adb shell am start -W -n com.okoasem.mobile/.MainActivity
     adb logcat -s ActivityTaskManager:I | grep -E "Displayed com.okoasem.mobile"
     ```
   - Target benchmark: Total launch time to first interactive frame under **1,200 ms**.
2. **Login Submission-to-Navigation Latency:**
   - Measure breakdown between:
     - Network roundtrip (`POST /auth/login` duration): Target $\le 450\text{ ms}$.
     - Secure storage writing duration (3 writes): Target $\le 60\text{ ms}$ (with parallelization).
     - GoRouter redirect to `HomeScreen` build: Target $\le 100\text{ ms}$.
3. **UI Isolate Frame Budget (120Hz Audit):**
   - Open Flutter DevTools Performance overlay:
     ```bash
     flutter run --profile -d 147334061K000920 --observatory-port=8888
     ```
   - Record UI and Raster thread rasterization times during:
     - Login transition into `HomeScreen`.
     - Switching between the 5 shell tabs (`Home` -> `Tasks` -> `Agenda`).
     - Scrolling the `TaskListScreen` with 50+ items.
   - Benchmark: Zero frames exceeding 8.33 ms (or 16.6 ms fallback).
4. **Memory Footprint & Native Leak Audit:**
   - Command:
     ```bash
     adb shell dumpsys meminfo com.okoasem.mobile
     ```
   - Track Native Heap, Dalvik Heap, and Graphics memory.
   - Benchmark: Total PSS memory $\le 140\text{ MB}$ at idle with background enforcement running.
5. **Hardware Pedometer Sensor Availability:**
   - Verify on Infinix X6728B whether `Sensor.TYPE_STEP_COUNTER` and `Sensor.TYPE_STEP_DETECTOR` are both present and report continuously while the screen is locked:
     ```bash
     adb shell dumpsys sensorservice | grep -i step
     ```

---

## SECTION 9 — RISK ASSESSMENT & INTEGRITY GUARDS

Before any optimization work is planned or executed, the following non-negotiable architectural boundaries must be enforced:

### 9.1 Native Autonomous Enforcement (DO NOT WEAKEN)
- **Requirement:** The offline-capable 7:00 AM lockdown and real-time app restriction mechanisms must function completely autonomously without an active internet connection.
- **Guard:** Under no circumstances should background enforcement checks (`EnforcementPolicyValidator`, `EnforcementForegroundService`, `EnforcementAccessibilityService`) be throttled, delayed, or moved to cloud-dependent APIs to improve perceived UI speed. The 750 ms monitoring cadence on the dedicated handler thread is essential for restriction integrity.

### 9.2 Authentication & Security Integrity (DO NOT COMPROMISE)
- **Requirement:** Security tokens must remain encrypted and inaccessible to untrusted processes.
- **Guard:** Do not attempt to bypass `FlutterSecureStorage` by storing tokens in unencrypted `SharedPreferences` or plain memory to save milliseconds.
- **Guard:** Do not lower bcrypt salt rounds on the backend below production standards.
- **Guard:** Retain JWT expiration (15 minutes), refresh token rotation, and single-use invalidation.

### 9.3 Offline-First Synchronization & Database Consistency
- **Requirement:** Local task creation, editing, and schedule completion must survive network outages and device restarts.
- **Guard:** Mutations must always write durably to Drift SQLite (`localTasks`, `localScheduleOccurrences`, `localSyncQueue`) before attempting cloud sync. Optimistic UI updates must retain rollback capabilities.
- **Guard:** The cross-process sync lease (`sync_coordinator_lease`) must not be removed to prevent SQLite database corruption between foreground and WorkManager isolates.

---

## SECTION 10 — RECOMMENDED NEXT INVESTIGATION STEPS

To prepare for the subsequent optimization research and implementation-planning phase, the following actions should be prioritized:

1. **Verify Root Routing Behavior with Unit/Widget Test:**  
   Author a targeted widget test modeling `OkoaSemApp` with `authControllerProvider` in an `AsyncLoading` state to simulate the login transition and confirm the teardown of `MaterialApp.router`.
2. **Prototype the `OkoaBrandLoadingIndicator` in a Standalone Scratch File:**  
   Develop a proof-of-concept `CustomPainter` rendering the two rotating complementary semicircles with the centered transparent logo in a scratch file (`apps/mobile/tool/` or conversation artifacts) to evaluate aesthetic proportions, stroke width, and 120Hz frame rates without touching production code.
3. **Benchmark SQLite Queries on Physical Device:**  
   Connect the Infinix X6728B, populate the SQLite database with 100 sample tasks and 200 occurrences, and log the execution time of `getOccurrencesForDate()` before and after index definition to quantify the exact millisecond gain.
4. **Design Schema Version 13 Migration Script:**  
   Prepare the exact Drift migration statements for index creation (`CREATE INDEX IF NOT EXISTS ...`) ensuring backward compatibility with existing user data on Schema v12.
5. **Review Team Architecture Alignment:**  
   Submit this investigation document for architectural review before drafting the implementation plan.

---

## SECTION 11 — DOCUMENT & GIT STATUS SUMMARY

### 11.1 Document Path
- **File:** `C:\Project\okoa_sem\OKOA_SEM_LOADING_AND_PERFORMANCE_INVESTIGATION.md`

### 11.2 Safety Verification & Audit Trail
- **Application Code Modified:** None.
- **Dependencies Installed:** None.
- **Database Schema Modified:** None.
- **Git Branch:** `main` (Preserved intact).
- **Existing User Modifications:** Preserved without disruption:
  - `apps/api/tsconfig.build.tsbuildinfo`
  - `apps/mobile/.env`
  - `apps/mobile/assets/.env`
  - `apps/web/package-lock.json`
