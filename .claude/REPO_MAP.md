# OKOA SEM Verified Codebase Symbol Map
Generated: 2026-12-03 05:58:07
Rule: Use ONLY the exact model, class, file, and method names listed below or verified via read_file.

## Prisma Models & Enums (apps/api/prisma/schema.prisma)
- **enum TaskType**
- **enum OccurrenceStatus**
- **enum OverrideRecordStatus**
- **enum PaymentTransactionStatus**
- **enum PaidOverrideType**
- **enum UserRole**
- **enum AccountStatus**
- **enum RestrictionEventType**
- **enum RestrictionOutcome**
- **enum SyncBatchOutcome**
- **enum SyncBatchStatus**
- **model User**
  - `id`: `String`
  - `email`: `String`
  - `displayName`: `String`
  - `passwordHash`: `String`
  - `role`: `UserRole`
  - `status`: `AccountStatus`
  - `resetCode`: `String?`
  - `resetCodeExpires`: `DateTime?`
  - `lastLoginAt`: `DateTime?`
  - `lastSyncAttemptAt`: `DateTime?`
  - `lastSyncSuccessAt`: `DateTime?`
  - `lastSyncStatus`: `String?`
  - `lastReportedPendingCount`: `Int`
  - `failedLoginAttempts`: `Int`
  - `lockedUntil`: `DateTime?`
  - `createdAt`: `DateTime`
  - `updatedAt`: `DateTime`
  - `refreshTokens`: `RefreshToken[]`
  - `adminSessions`: `AdminSession[]`
  - `tasks`: `Task[]`
  - `scheduleTemplates`: `ScheduleTemplate[]`
  - `scheduleOccurrences`: `ScheduleOccurrence[]`
  - `completionRecords`: `CompletionRecord[]`
  - `overrideRecords`: `OverrideRecord[]`
  - `paymentTransactions`: `PaymentTransaction[]`
  - `auditLogs`: `AuditLog[]`
  - `restrictionEvents`: `RestrictionEvent[]`
  - `syncBatchLogs`: `SyncBatchLog[]`
  - `syncProcessedMutations`: `SyncProcessedMutation[]`
- **model RefreshToken**
  - `id`: `String`
  - `tokenHash`: `String`
  - `userId`: `String`
  - `user`: `User`
  - `expiresAt`: `DateTime`
  - `revokedAt`: `DateTime?`
  - `createdAt`: `DateTime`
- **model Task**
  - `id`: `String`
  - `userId`: `String`
  - `user`: `User`
  - `templateId`: `String?`
  - `template`: `ScheduleTemplate?`
  - `title`: `String`
  - `description`: `String?`
  - `taskType`: `TaskType`
  - `targetDurationMinutes`: `Int?`
  - `targetStepCount`: `Int?`
  - `allowedPackages`: `String[]`
  - `isArchived`: `Boolean`
  - `version`: `Int`
  - `createdAt`: `DateTime`
  - `updatedAt`: `DateTime`
  - `deletedAt`: `DateTime?`
  - `completionRecords`: `CompletionRecord[]`
  - `overrideRecords`: `OverrideRecord[]`
  - `paymentTransactions`: `PaymentTransaction[]`
- **model ScheduleTemplate**
  - `id`: `String`
  - `userId`: `String`
  - `user`: `User`
  - `name`: `String`
  - `startTime`: `String`
  - `endTime`: `String`
  - `daysOfWeek`: `Int[]`
  - `recurrenceType`: `String`
  - `isActive`: `Boolean`
  - `timezone`: `String?`
  - `version`: `Int`
  - `createdAt`: `DateTime`
  - `updatedAt`: `DateTime`
  - `deletedAt`: `DateTime?`
  - `tasks`: `Task[]`
  - `occurrences`: `ScheduleOccurrence[]`
- **model ScheduleOccurrence**
  - `id`: `String`
  - `templateId`: `String`
  - `template`: `ScheduleTemplate`
  - `userId`: `String`
  - `user`: `User`
  - `scheduledDate`: `String`
  - `timezone`: `String?`
  - `actualStartTime`: `DateTime?`
  - `actualEndTime`: `DateTime?`
  - `status`: `OccurrenceStatus`
  - `version`: `Int`
  - `createdAt`: `DateTime`
  - `updatedAt`: `DateTime`
  - `completionRecords`: `CompletionRecord[]`
  - `overrideRecords`: `OverrideRecord[]`
  - `paymentTransactions`: `PaymentTransaction[]`
- **model PaymentTransaction**
  - `id`: `String`
  - `userId`: `String`
  - `user`: `User`
  - `occurrenceId`: `String`
  - `occurrence`: `ScheduleOccurrence`
  - `idempotencyKey`: `String`
  - `phoneNumber`: `String`
  - `amount`: `Decimal`
  - `status`: `PaymentTransactionStatus`
  - `merchantRequestId`: `String?`
  - `checkoutRequestId`: `String?`
  - `mpesaReceiptNumber`: `String?`
  - `resultCode`: `Int?`
  - `resultDescription`: `String?`
  - `callbackPayload`: `Json?`
  - `overrideType`: `PaidOverrideType?`
  - `partialStartTime`: `DateTime?`
  - `confirmedAt`: `DateTime?`
  - `consumedAt`: `DateTime?`
  - `overrideRecord`: `OverrideRecord?`
  - `createdAt`: `DateTime`
  - `updatedAt`: `DateTime`
  - `task`: `Task?`
  - `taskId`: `String?`
- **model CompletionRecord**
  - `id`: `String`
  - `occurrenceId`: `String`
  - `occurrence`: `ScheduleOccurrence`
  - `taskId`: `String`
  - `task`: `Task`
  - `userId`: `String`
  - `user`: `User`
  - `completedAt`: `DateTime`
  - `proofDetails`: `Json`
  - `version`: `Int`
  - `createdAt`: `DateTime`
  - `updatedAt`: `DateTime`
- **model OverrideRecord**
  - `id`: `String`
  - `userId`: `String`
  - `user`: `User`
  - `occurrenceId`: `String?`
  - `occurrence`: `ScheduleOccurrence?`
  - `taskId`: `String?`
  - `task`: `Task?`
  - `createdAt`: `DateTime`
  - `expiresAt`: `DateTime`
  - `localDayKey`: `String`
  - `status`: `OverrideRecordStatus`
  - `isEmergency`: `Boolean`
  - `reason`: `String`
  - `paymentTransactionId`: `String?`
  - `paymentTransaction`: `PaymentTransaction?`
  - `version`: `Int`
  - `updatedAt`: `DateTime`
- **model AuditLog**
  - `id`: `String`
  - `userId`: `String`
  - `user`: `User`
  - `eventCategory`: `String`
  - `outcome`: `String`
  - `metadata`: `Json`
  - `createdAt`: `DateTime`
- **model AdminSession**
  - `id`: `String`
  - `adminUserId`: `String`
  - `adminUser`: `User`
  - `tokenHash`: `String`
  - `csrfToken`: `String`
  - `ipAddress`: `String?`
  - `userAgent`: `String?`
  - `expiresAt`: `DateTime`
  - `revokedAt`: `DateTime?`
  - `lastActiveAt`: `DateTime`
  - `createdAt`: `DateTime`
- **model AdminAuditLog**
  - `id`: `String`
  - `actorAdminId`: `String?`
  - `actorEmail`: `String`
  - `action`: `String`
  - `targetType`: `String`
  - `targetId`: `String?`
  - `outcome`: `String`
  - `ipAddress`: `String?`
  - `userAgent`: `String?`
  - `metadata`: `Json`
  - `createdAt`: `DateTime`
- **model RestrictionEvent**
  - `id`: `String`
  - `userId`: `String`
  - `user`: `User`
  - `taskId`: `String?`
  - `occurrenceId`: `String?`
  - `overrideRecordId`: `String?`
  - `eventType`: `RestrictionEventType`
  - `outcome`: `RestrictionOutcome`
  - `reason`: `String`
  - `restrictedCount`: `Int`
  - `localDayKey`: `String?`
  - `occurredAt`: `DateTime`
  - `receivedAt`: `DateTime`
  - `metadata`: `Json`
- **model SyncProcessedMutation**
  - `id`: `String`
  - `userId`: `String`
  - `user`: `User`
  - `entityType`: `String`
  - `entityId`: `String`
  - `action`: `String`
  - `status`: `String`
  - `processedAt`: `DateTime`
- **model SyncBatchLog**
  - `id`: `String`
  - `batchId`: `String`
  - `userId`: `String`
  - `user`: `User`
  - `receivedCount`: `Int`
  - `acceptedCount`: `Int`
  - `duplicateCount`: `Int`
  - `conflictCount`: `Int`
  - `rejectedCount`: `Int`
  - `outcome`: `SyncBatchOutcome?`
  - `status`: `SyncBatchStatus`
  - `startedAt`: `DateTime`
  - `updatedAt`: `DateTime`
  - `completedAt`: `DateTime?`
  - `totalItems`: `Int`
  - `processedItems`: `Int`
  - `successfulItems`: `Int`
  - `failedItems`: `Int`
  - `currentStage`: `String?`
  - `errorSummary`: `String?`
  - `reportedPendingCount`: `Int?`
  - `receivedAt`: `DateTime`
  - `processedAt`: `DateTime`

## NestJS Backend Classes & Methods (apps/api/src)
### apps\api\src\app.controller.ts
- `export class AppController {`
- `getHello(): string {`
### apps\api\src\app.module.ts
- `export class AppModule implements NestModule {`
- `configure(consumer: MiddlewareConsumer) {`
### apps\api\src\app.service.ts
- `export class AppService {`
- `getHello(): string {`
### apps\api\src\admin\admin.module.ts
- `export class AdminModule {}`
### apps\api\src\admin\audit\admin-audit.controller.ts
- `export class AdminAuditController {`
- `async listLogs(@Query() query: AuditLogsFilterDto) {`
### apps\api\src\admin\audit\admin-audit.module.ts
- `export class AdminAuditModule {}`
### apps\api\src\admin\audit\admin-audit.service.ts
- `export interface AdminAuditEntry {`
- `export class AdminAuditService {`
- `async record(entry: AdminAuditEntry): Promise<void> {`
- `async listAuditLogs(query: {`
### apps\api\src\admin\auth\admin-auth.controller.ts
- `export class AdminAuthController {`
- `async login(`
- `async refresh(`
- `async logout(`
- `async me(`
- `async sessions(@CurrentAdmin() admin: AdminPrincipal) {`
- `async revokeSession(`
### apps\api\src\admin\auth\admin-auth.module.ts
- `export class AdminAuthModule {}`
### apps\api\src\admin\auth\admin-auth.service.ts
- `export interface RequestClientMeta {`
- `export interface AdminAuthSessionResult {`
- `export class AdminAuthService {`
- `async login(`
- `async refresh(`
- `async logout(admin: AdminPrincipal, meta: RequestClientMeta): Promise<void> {`
- `async listSessions(admin: AdminPrincipal) {`
- `async revokeSession(`
### apps\api\src\admin\auth\decorators\current-admin.decorator.ts
- `export interface AdminPrincipal {`
### apps\api\src\admin\auth\dto\admin-auth.dto.ts
- `export class AdminLoginDto {`
### apps\api\src\admin\auth\guards\admin-csrf.guard.ts
- `export class AdminCsrfGuard implements CanActivate {`
- `canActivate(context: ExecutionContext): boolean {`
### apps\api\src\admin\auth\guards\admin-jwt.guard.ts
- `export interface AdminAuthenticatedRequest extends Request {`
- `export class AdminJwtGuard implements CanActivate {`
- `async canActivate(context: ExecutionContext): Promise<boolean> {`
### apps\api\src\admin\common\admin-pagination.dto.ts
- `export class AdminPaginationQueryDto {`
- `export interface PaginatedResult<T> {`
### apps\api\src\admin\dashboard\admin-dashboard.controller.ts
- `export class AdminDashboardController {`
- `async getStats() {`
- `async getOverview() {`
- `async getTrends(@Query('days') days?: string) {`
- `async getActivity(@Query('limit') limit?: string) {`
### apps\api\src\admin\dashboard\admin-dashboard.service.ts
- `export interface DashboardOverview {`
- `export interface DailyTrendPoint {`
- `export class AdminDashboardService {`
- `async getOverview(): Promise<DashboardOverview> {`
- `async getTrends(days: number = 14): Promise<DailyTrendPoint[]> {`
- `async getRecentActivity(limit: number = 20) {`
### apps\api\src\admin\payments\admin-payments.controller.ts
- `export class AdminPaymentsController {`
- `async listPayments(@Query() query: PaymentsFilterDto) {`
- `async getSummary() {`
- `async getPaymentById(@Param('id') id: string) {`
### apps\api\src\admin\payments\admin-payments.service.ts
- `export class AdminPaymentsService {`
- `async listPayments(`
- `async getPaymentById(id: string) {`
- `async getSummary() {`
### apps\api\src\admin\reports\admin-reports.controller.ts
- `export class AdminReportsController {`
- `async exportReport(`
### apps\api\src\admin\reports\admin-reports.service.ts
- `export class AdminReportsService {`
- `async generateReport(`
### apps\api\src\admin\restrictions\admin-restrictions.controller.ts
- `export class AdminRestrictionsController {`
- `async listRestrictions(@Query() query: RestrictionsFilterDto) {`
- `async listOverrides(@Query() query: OverridesFilterDto) {`
### apps\api\src\admin\restrictions\admin-restrictions.service.ts
- `export class AdminRestrictionsService {`
- `async listRestrictionEvents(`
- `async listOverrides(`
### apps\api\src\admin\sync\admin-sync.controller.ts
- `export class AdminSyncController {`
- `async listBatches(@Query() query: SyncBatchesFilterDto) {`
- `async getSummary() {`
### apps\api\src\admin\sync\admin-sync.service.ts
- `export class AdminSyncService {`
- `async listBatches(`
- `async getSummary() {`
### apps\api\src\admin\tasks\admin-tasks.controller.ts
- `export class AdminTasksController {`
- `async listTasks(@Query() query: TasksFilterQueryDto) {`
- `async listOccurrences(@Query() query: OccurrencesFilterQueryDto) {`
- `async getTaskById(@Param('id') id: string) {`
### apps\api\src\admin\tasks\admin-tasks.service.ts
- `export class AdminTasksService {`
- `async listTasks(`
- `async getTaskById(id: string) {`
- `async listOccurrences(`
### apps\api\src\admin\users\admin-users.controller.ts
- `export class AdminUsersController {`
- `async listUsers(@Query() query: UsersFilterQueryDto) {`
- `async getUserById(@Param('id') id: string) {`
- `async updateUserStatus(`
### apps\api\src\admin\users\admin-users.service.ts
- `export interface AdminUserListItem {`
- `export class AdminUsersService {`
- `async listUsers(`
- `async getUserById(id: string) {`
- `async updateUserStatus(`
### apps\api\src\auth\auth.controller.ts
- `export class AuthController {`
- `async register(@Body() dto: RegisterDto) {`
- `async login(@Body() dto: LoginDto) {`
- `async refresh(@Body() dto: RefreshDto) {`
- `async forgotPassword(@Body() dto: ForgotPasswordDto) {`
- `async resetPassword(@Body() dto: ResetPasswordDto) {`
- `async logout(`
- `async getProfile(@CurrentUser() user: CurrentUserPayload) {`
- `async getSessions(@CurrentUser() user: CurrentUserPayload) {`
- `async revokeSession(`
- `async deleteAccount(@CurrentUser() user: CurrentUserPayload) {`
### apps\api\src\auth\auth.module.ts
- `export class AuthModule {}`
### apps\api\src\auth\auth.service.ts
- `export class AuthService {`
- `private hashToken(token: string): string {`
- `private generateRefreshToken(): string {`
- `private async generateTokens(user: { id: string; email: string }) {`
- `async register(dto: RegisterDto) {`
- `async login(dto: LoginDto) {`
- `async refresh(dto: RefreshDto) {`
- `async forgotPassword(dto: ForgotPasswordDto) {`
- `async resetPassword(dto: ResetPasswordDto) {`
- `async logout(userId: string, dto?: LogoutDto) {`
- `async listSessions(userId: string) {`
- `async revokeSession(userId: string, sessionId: string) {`
- `async deleteAccount(userId: string) {`
### apps\api\src\auth\decorators\current-user.decorator.ts
- `export interface CurrentUserPayload {`
### apps\api\src\auth\dto\login.dto.ts
- `export class LoginDto {`
### apps\api\src\auth\dto\logout.dto.ts
- `export class LogoutDto {`
### apps\api\src\auth\dto\password-recovery.dto.ts
- `export class ForgotPasswordDto {`
- `export class ResetPasswordDto {`
### apps\api\src\auth\dto\refresh.dto.ts
- `export class RefreshDto {`
### apps\api\src\auth\dto\register.dto.ts
- `export class RegisterDto {`
### apps\api\src\auth\guards\jwt-auth.guard.ts
- `export class JwtAuthGuard extends AuthGuard('jwt') {`
### apps\api\src\auth\strategies\jwt.strategy.ts
- `export interface JwtPayload {`
- `export class JwtStrategy extends PassportStrategy(Strategy) {`
- `async validate(payload: JwtPayload) {`
### apps\api\src\common\middleware\logger.middleware.ts
- `export class LoggerMiddleware implements NestMiddleware {`
- `use(req: Request, res: Response, next: NextFunction): void {`
- `private sanitizeUrl(rawUrl: string): string {`
### apps\api\src\health\health.controller.ts
- `export class HealthController {`
- `checkLive() {`
- `checkReady() {`
### apps\api\src\health\health.module.ts
- `export class HealthModule {}`
### apps\api\src\payments\daraja.client.ts
- `export interface DarajaStkResult {`
- `export interface DarajaQueryResult {`
- `export class DarajaClient {`
- `private requireConfig(): void {`
- `private timestamp(): string {`
- `private async accessToken(): Promise<string> {`
- `async initiateStkPush(`
- `async queryStkPush(checkoutRequestId: string): Promise<DarajaQueryResult> {`
### apps\api\src\payments\payments.controller.ts
- `export class PaymentsController {`
- `export class DarajaWebhookController {`
### apps\api\src\payments\payments.module.ts
- `export class PaymentsModule {}`
### apps\api\src\payments\payments.service.ts
- `export class PaymentsService {`
- `private normalizePhone(value: string): string {`
- `private publicTransaction(tx: any) {`
- `async initiate(userId: string, dto: InitiatePaymentDto) {`
- `async getForUser(userId: string, transactionId: string) {`
- `async activeForOccurrence(userId: string, occurrenceId: string) {`
- `async refresh(userId: string, transactionId: string) {`
- `async handleCallback(payload: Record<string, unknown>) {`
- `async consume(`
### apps\api\src\payments\dto\consume-entitlement.dto.ts
- `export enum PaidOverrideTypeDto {`
- `export class ConsumeEntitlementDto {`
- `export class PaymentStatusParamDto {`
### apps\api\src\payments\dto\daraja-callback.dto.ts
- `export class DarajaCallbackDto {`
### apps\api\src\payments\dto\initiate-payment.dto.ts
- `export class InitiatePaymentDto {`
### apps\api\src\prisma\prisma.module.ts
- `export class PrismaModule {}`
### apps\api\src\prisma\prisma.service.ts
- `export class PrismaService`
- `async onModuleInit() {`
- `async onModuleDestroy() {`
### apps\api\src\schedules\schedule-templates.controller.ts
- `export class ScheduleTemplatesController {`
- `async create(`
- `async findAll(@CurrentUser() user: CurrentUserPayload) {`
- `async findOne(`
- `async update(`
- `async remove(`
### apps\api\src\schedules\schedule-templates.service.ts
- `export class ScheduleTemplatesService {`
- `private validateTimeSequence(startTime: string, endTime: string): void {`
- `async create(userId: string, dto: CreateScheduleTemplateDto) {`
- `async findAll(userId: string) {`
- `async findOne(userId: string, id: string) {`
- `async update(userId: string, id: string, dto: UpdateScheduleTemplateDto) {`
- `async remove(userId: string, id: string) {`
### apps\api\src\schedules\schedules.module.ts
- `export class SchedulesModule {}`
### apps\api\src\schedules\dto\create-schedule-template.dto.ts
- `export class CreateScheduleTemplateDto {`
### apps\api\src\schedules\dto\is-after-time.decorator.ts
- `validate(value: unknown, args: ValidationArguments) {`
- `defaultMessage(args: ValidationArguments) {`
### apps\api\src\schedules\dto\update-schedule-template.dto.ts
- `export class UpdateScheduleTemplateDto {`
### apps\api\src\sync\sync.controller.ts
- `export class SyncController {`
- `async synchronize(`
### apps\api\src\sync\sync.module.ts
- `export class SyncModule {}`
### apps\api\src\sync\sync.service.ts
- `export class SyncService {`
- `async synchronize(`
### apps\api\src\sync\dto\mutation.dto.ts
- `export enum SyncEntityType {`
- `export enum SyncAction {`
- `export class MutationDto {`
### apps\api\src\sync\dto\sync-request.dto.ts
- `export class SyncRequestDto {`
### apps\api\src\sync\dto\sync-response.dto.ts
- `export interface SyncConflict {`
- `export interface SyncRejectedMutation {`
- `export interface SyncDeltas {`
- `export class SyncResponseDto {`
### apps\api\src\tasks\tasks.controller.ts
- `export class TasksController {`
- `async create(`
- `async findAll(@CurrentUser() user: CurrentUserPayload) {`
- `async findOne(`
- `async update(`
- `async remove(`
### apps\api\src\tasks\tasks.module.ts
- `export class TasksModule {}`
### apps\api\src\tasks\tasks.service.ts
- `export class TasksService {`
- `async create(userId: string, dto: CreateTaskDto) {`
- `async findAll(userId: string) {`
- `async findOne(userId: string, id: string) {`
- `async update(userId: string, id: string, dto: UpdateTaskDto) {`
- `async remove(userId: string, id: string) {`
### apps\api\src\tasks\dto\create-task.dto.ts
- `export class CreateTaskDto {`
### apps\api\src\tasks\dto\update-task.dto.ts
- `export class UpdateTaskDto {`
### apps\api\src\users\users.controller.ts
- `export class UsersController {`
- `async deleteAccount(@CurrentUser() user: CurrentUserPayload) {`
### apps\api\src\users\users.module.ts
- `export class UsersModule {}`
### apps\api\src\users\users.service.ts
- `export class UsersService {`
- `async hashPassword(password: string): Promise<string> {`
- `async comparePasswords(password: string, hash: string): Promise<boolean> {`
- `async create(data: {`
- `async findByEmail(email: string) {`
- `async findById(id: string) {`
- `async deleteAccount(userId: string) {`

## Flutter Mobile Classes & Methods (apps/mobile/lib)
### apps\mobile\lib\main.dart
- `void main() async {`
- `class OkoaSemApp extends ConsumerStatefulWidget {`
- `class _OkoaSemAppState extends ConsumerState<OkoaSemApp>`
- `void initState() {`
- `void dispose() {`
- `void didChangeAppLifecycleState(AppLifecycleState state) {`
- `class Phase3IntegrationScreen extends ConsumerStatefulWidget {`
- `class _Phase3IntegrationScreenState`
- `void initState() {`
- `void dispose() {`
- `void didChangeAppLifecycleState(AppLifecycleState state) {`
- `Future<void> _checkPlatformCapability() async {`
- `void _triggerSimulatedFailure() {`
- `Future<void> _showAddTaskDialog() async {`
### apps\mobile\lib\app\router\app_router.dart
- `class RouterNotifier extends ChangeNotifier {`
- `Future<void> navigateToRestriction(String blockedPackage) async {`
### apps\mobile\lib\core\config\env_config.dart
- `class EnvConfig {`
- `Future<void> initialize() async {`
### apps\mobile\lib\core\database\app_database.dart
- `class AppPreferences extends Table {`
- `class LocalDailySchedules extends Table {`
- `class LocalTasks extends Table {`
- `class LocalOverrides extends Table {`
- `class LocalScheduleTemplates extends Table {`
- `class LocalScheduleOccurrences extends Table {`
- `class LocalCompletionRecords extends Table {`
- `class LocalOverrideRecords extends Table {`
- `class LocalSyncQueue extends Table {`
- `class LocalRestrictionEvents extends Table {`
- `class AppDatabase extends _$AppDatabase {`
### apps\mobile\lib\core\database\preferences_repository.dart
- `abstract class PreferencesRepository {`
- `Future<String?> getString(String key);`
- `Future<void> setString(String key, String value);`
- `Future<void> remove(String key);`
- `Future<void> clear();`
- `Future<bool> hasCompletedOnboarding();`
- `Future<void> setOnboardingCompleted(bool isCompleted);`
- `Future<PlanningDeadlineConfig?> getDailyPlanningDeadline();`
- `Future<void> setDailyPlanningDeadline(PlanningDeadlineConfig config);`
- `Future<DateTime?> getDailyPlanCompletion(DateTime targetDate);`
- `Future<void> setDailyPlanCompletion(`
- `Future<DateTime?> getDailyPlanMissedAt(DateTime targetDate);`
- `Future<void> setDailyPlanMissed(DateTime targetDate, DateTime missedAt);`
- `Future<DateTime?> getLastSyncTimestamp();`
- `Future<void> setLastSyncTimestamp(DateTime timestamp);`
- `class PreferencesRepositoryImpl implements PreferencesRepository {`
- `Future<String?> getString(String key) async {`
- `Future<void> setString(String key, String value) async {`
- `Future<void> remove(String key) async {`
- `Future<void> clear() async {`
- `Future<bool> hasCompletedOnboarding() async {`
- `Future<void> setOnboardingCompleted(bool isCompleted) async {`
- `Future<PlanningDeadlineConfig?> getDailyPlanningDeadline() async {`
- `Future<void> setDailyPlanningDeadline(PlanningDeadlineConfig config) async {`
- `Future<DateTime?> getDailyPlanCompletion(DateTime targetDate) async {`
- `Future<void> setDailyPlanCompletion(`
- `Future<DateTime?> getDailyPlanMissedAt(DateTime targetDate) async {`
- `Future<void> setDailyPlanMissed(`
- `Future<DateTime?> getLastSyncTimestamp() async {`
- `Future<void> setLastSyncTimestamp(DateTime timestamp) async {`
### apps\mobile\lib\core\errors\exceptions.dart
- `class DatabaseException implements Exception {`
- `String toString() =>`
- `class TaskNotFoundException extends DatabaseException {`
- `class TimezoneAnomalyException implements Exception {`
- `String toString() => 'TimezoneAnomalyException: $message';`
### apps\mobile\lib\core\errors\failures.dart
- `String toString() =>`
### apps\mobile\lib\core\logging\app_logger.dart
- `enum LogLevel { debug, info, warning, error }`
- `class AppLogger {`
- `void debug(String message, [dynamic error, StackTrace? stackTrace]) {`
- `void info(String message, [dynamic error, StackTrace? stackTrace]) {`
- `void warning(String message, [dynamic error, StackTrace? stackTrace]) {`
- `void error(String message, [dynamic error, StackTrace? stackTrace]) {`
- `void _log(`
### apps\mobile\lib\core\platform\auth_interceptor.dart
- `class AuthInterceptor extends QueuedInterceptor {`
- `Future<void> onRequest(`
- `Future<void> onError(`
- `Future<void> _purgeCredentials() async {`
### apps\mobile\lib\core\platform\capability_status.dart
- `enum CapabilityStatus {`
### apps\mobile\lib\core\platform\method_channel_capability_service.dart
- `class MethodChannelCapabilityService implements PlatformCapabilityService {`
- `Future<CapabilityStatus> checkCapabilityAvailability(`
- `Future<void> requestCapabilityEnvironment(String capabilityName) async {`
### apps\mobile\lib\core\platform\platform_capability_service.dart
- `abstract class PlatformCapabilityService {`
- `Future<CapabilityStatus> checkCapabilityAvailability(String capabilityName);`
- `Future<void> requestCapabilityEnvironment(String capabilityName);`
### apps\mobile\lib\core\providers\platform_providers.dart
- `class DeveloperModeNotifier extends Notifier<bool> {`
- `bool build() {`
- `void activate() {`
- `void deactivate() {`
### apps\mobile\lib\core\utilities\result.dart
- `String toString() => 'Result.success($value)';`
- `String toString() => 'Result.failure($failure)';`
### apps\mobile\lib\core\utilities\task_duration_validator.dart
- `class TaskDurationValidator {`
### apps\mobile\lib\core\utilities\time_service.dart
- `abstract class TimeService {`
- `String currentTimeZone();`
- `class LocalTimeServiceImpl implements TimeService {`
- `String currentTimeZone() {`
### apps\mobile\lib\features\auth\data\remote_auth_repository_impl.dart
- `class RemoteAuthRepositoryImpl implements AuthRepository {`
- `Future<void> forgotPassword(String email) async {`
- `Future<void> resetPassword(`
### apps\mobile\lib\features\auth\domain\entities\user_entity.dart
- `class UserEntity {`
- `String toString() =>`
### apps\mobile\lib\features\auth\domain\repositories\auth_repository.dart
- `abstract class AuthRepository {`
### apps\mobile\lib\features\auth\presentation\controllers\auth_controller.dart
- `class AuthController extends AsyncNotifier<UserEntity?> {`
- `Future<UserEntity?> build() async {`
- `Future<UserEntity?> _recoverFromSecureStorage() async {`
- `Future<void> logout() async {`
- `Future<void> forgotPassword(String email) async {`
- `Future<void> resetPassword(`
- `void clearError() {`
- `void handleSessionExpired() {`
### apps\mobile\lib\features\auth\presentation\screens\forgot_password_screen.dart
- `class ForgotPasswordScreen extends ConsumerStatefulWidget {`
- `class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {`
- `Future<void> _submitRequest() async {`
- `void dispose() {`
### apps\mobile\lib\features\auth\presentation\screens\login_screen.dart
- `class LoginScreen extends ConsumerStatefulWidget {`
- `class _LoginScreenState extends ConsumerState<LoginScreen> {`
- `void dispose() {`
- `Future<void> _handleLogin() async {`
### apps\mobile\lib\features\auth\presentation\screens\register_screen.dart
- `class RegisterScreen extends ConsumerStatefulWidget {`
- `class _RegisterScreenState extends ConsumerState<RegisterScreen> {`
- `void dispose() {`
- `Future<void> _handleRegister() async {`
### apps\mobile\lib\features\auth\presentation\screens\reset_password_screen.dart
- `class ResetPasswordScreen extends ConsumerStatefulWidget {`
- `class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {`
- `Future<void> _submitReset() async {`
- `void dispose() {`
### apps\mobile\lib\features\dashboard\presentation\screens\home_screen.dart
- `class HomeScreen extends ConsumerStatefulWidget {`
- `class _HomeScreenState extends ConsumerState<HomeScreen>`
- `void initState() {`
- `void didChangeAppLifecycleState(AppLifecycleState state) {`
- `void dispose() {`
- `Future<void> _triggerFullRefresh() async {`
- `class TodayCommitmentsState {`
- `bool _isDateInTodayRange(`
- `bool _isTaskCompleted(TaskEntity task) {`
- `bool isTaskItemCompleted(TaskEntity task) {`
- `class _HomeHeader extends StatelessWidget {`
- `class _CircularHeaderButton extends StatelessWidget {`
- `class _TodayProgressCard extends StatelessWidget {`
- `class _QuickActionsRow extends StatelessWidget {`
- `class _TodayTasksSection extends StatelessWidget {`
- `class _TomorrowUnwrittenCard extends StatelessWidget {`
- `class _MovementSection extends StatelessWidget {`
### apps\mobile\lib\features\enforcement\data\enforcement_audit_service.dart
- `abstract class EnforcementAuditService {`
- `Future<void> recordEvent(EnforcementAuditEvent event);`
- `Future<void> clearLogs();`
- `class LocalEnforcementAuditServiceImpl implements EnforcementAuditService {`
- `Future<void> recordEvent(EnforcementAuditEvent event) async {`
- `Future<void> clearLogs() async {`
### apps\mobile\lib\features\enforcement\data\enforcement_platform_service.dart
- `abstract class EnforcementPlatformService {`
- `Future<void> updateRestrictedPackages(List<String> packageNames);`
- `Future<bool> isAccessibilityServiceActive();`
- `Future<bool> isAccessibilityServiceEnabled();`
- `Future<void> requestAccessibilitySettings();`
- `Future<bool> setEnforcementActive(bool active);`
- `Future<bool> isEnforcementActive();`
- `Future<String?> getLatestBlockedPackage();`
- `Future<void> scheduleTaskStartTrigger({`
- `Future<void> cancelTaskStartTrigger(String taskId);`
- `Future<bool> startForegroundService();`
- `Future<bool> stopForegroundService();`
- `Future<bool> isForegroundServiceRunning();`
- `Future<void> syncScheduledTasksPolicy({`
- `class MethodChannelEnforcementPlatformService`
- `Future<dynamic> _handleNativeMethodCall(MethodCall call) async {`
- `Future<void> updateRestrictedPackages(List<String> packageNames) async {`
- `Future<bool> isAccessibilityServiceActive() async {`
- `Future<bool> isAccessibilityServiceEnabled() async {`
- `Future<void> requestAccessibilitySettings() async {`
- `Future<bool> setEnforcementActive(bool active) async {`
- `Future<bool> isEnforcementActive() async {`
- `Future<String?> getLatestBlockedPackage() async {`
- `Future<void> scheduleTaskStartTrigger({`
- `Future<void> cancelTaskStartTrigger(String taskId) async {`
- `Future<bool> startForegroundService() async {`
- `Future<bool> stopForegroundService() async {`
- `Future<bool> isForegroundServiceRunning() async {`
- `Future<void> syncScheduledTasksPolicy({`
### apps\mobile\lib\features\enforcement\data\repositories\local_override_repository_impl.dart
- `class LocalOverrideRepositoryImpl implements OverrideRepository {`
- `Future<OverrideSessionEntity?> getActiveOverride({`
- `Future<void> expireActiveOverrides(DateTime currentTime) async {`
- `Future<OverrideSessionEntity> createOverride({`
- `Future<void> expireOverride(String overrideId) async {`
- `Future<void> cancelOverride(String overrideId) async {`
### apps\mobile\lib\features\enforcement\domain\entities\enforcement_audit_event.dart
- `class EnforcementAuditCategories {`
- `class EnforcementAuditEvent {`
- `String toString() {`
### apps\mobile\lib\features\enforcement\domain\entities\enforcement_health.dart
- `enum EnforcementHealth {`
### apps\mobile\lib\features\enforcement\domain\entities\enforcement_policy_result.dart
- `class EnforcementPolicyResult {`
- `bool isPackageRestricted(String packageName) =>`
- `bool isPackagePermitted(String packageName) =>`
- `String toString() {`
### apps\mobile\lib\features\enforcement\domain\entities\enforcement_state_entity.dart
- `enum EnforcementMode {`
- `class EnforcementStateEntity {`
- `String toString() {`
### apps\mobile\lib\features\enforcement\domain\entities\enforcement_status.dart
- `enum EnforcementStatus {`
### apps\mobile\lib\features\enforcement\domain\entities\override_session_entity.dart
- `class OverrideSessionEntity {`
- `bool isExpired(DateTime currentTime) {`
- `int remainingSeconds(DateTime currentTime) {`
- `String toString() {`
### apps\mobile\lib\features\enforcement\domain\entities\override_status.dart
- `enum OverrideStatus {`
### apps\mobile\lib\features\enforcement\domain\entities\user_enforcement_status.dart
- `enum UserEnforcementStatus {`
### apps\mobile\lib\features\enforcement\domain\repositories\override_repository.dart
- `abstract class OverrideRepository {`
- `Future<OverrideSessionEntity?> getActiveOverride({DateTime? currentTime});`
- `Future<OverrideSessionEntity> createOverride({`
- `Future<void> expireActiveOverrides(DateTime currentTime);`
- `Future<void> expireOverride(String overrideId);`
- `Future<void> cancelOverride(String overrideId);`
### apps\mobile\lib\features\enforcement\domain\services\daily_plan_eligibility.dart
- `class DailyPlanEligibility {`
### apps\mobile\lib\features\enforcement\domain\services\enforcement_policy_engine.dart
- `class EnforcementPolicyEngine {`
- `bool logAndReturn(`
- `bool logAndReturn(`
### apps\mobile\lib\features\enforcement\domain\services\override_policy_engine.dart
- `class OverrideDecision {`
- `String toString() {`
- `class OverridePolicyEngine {`
### apps\mobile\lib\features\enforcement\presentation\controllers\emergency_controller.dart
- `class EmergencyController extends AsyncNotifier<OverrideSessionEntity?> {`
- `Future<OverrideSessionEntity?> build() async {`
- `Future<OverrideSessionEntity> activateEmergencyAccess({`
- `Future<void> endEmergencyAccess() async {`
### apps\mobile\lib\features\enforcement\presentation\controllers\enforcement_controller.dart
- `class EnforcementController extends AsyncNotifier<EnforcementPolicyResult>`
- `Future<EnforcementPolicyResult> build() async {`
- `void didChangeAppLifecycleState(AppLifecycleState state) {`
- `Future<EnforcementPolicyResult> _evaluateAndSynchronize() async {`
- `Future<void> _syncPolicyToNative({`
- `Future<bool> revalidateRestrictionTrigger({`
- `Future<void> refreshEnforcement() async {`
### apps\mobile\lib\features\enforcement\presentation\controllers\enforcement_health_controller.dart
- `class EnforcementHealthController extends AsyncNotifier<EnforcementHealth> {`
- `Future<EnforcementHealth> build() async {`
- `Future<EnforcementHealth> _evaluateHealth() async {`
- `Future<void> checkHealth() async {`
- `Future<void> requestAccessibilitySettings() async {`
### apps\mobile\lib\features\enforcement\presentation\controllers\lockdown_controller.dart
- `class LockdownController extends AsyncNotifier<bool> {`
- `Future<bool> build() async {`
- `Future<bool> _evaluateLockdown({`
- `void _scheduleTimers(DateTime now) {`
- `Future<void> reevaluate() async {`
- `Future<void> _syncNativeLockdown(bool isLocked, {String? dayKey}) async {`
### apps\mobile\lib\features\enforcement\presentation\controllers\override_ui_controller.dart
- `class OverrideUiState {`
- `class OverrideUiController extends AsyncNotifier<OverrideUiState> {`
- `Future<OverrideUiState> build() async {`
- `Future<OverrideUiState> _fetchCurrentState() async {`
- `Future<void> refresh() async {`
- `Future<OverrideSessionEntity> requestOverride({`
- `Future<void> cancelActiveOverride() async {`
### apps\mobile\lib\features\enforcement\presentation\screens\focus_dashboard_screen.dart
- `class FocusDashboardScreen extends ConsumerStatefulWidget {`
- `class _FocusDashboardScreenState extends ConsumerState<FocusDashboardScreen>`
- `void initState() {`
- `void didChangeAppLifecycleState(AppLifecycleState state) {`
- `void dispose() {`
- `Future<void> _triggerFullRefresh() async {`
- `bool _isTaskRunningAt(TaskEntity task, DateTime now) {`
- `bool _isTaskCompletedAt(TaskEntity task, DateTime now) {`
- `String _formatTime(DateTime dt) {`
- `String _formatScheduleWindow(TaskEntity task, DateTime now) {`
- `class _FocusHeader extends StatelessWidget {`
- `class _ProtectionHealthSection extends StatelessWidget {`
- `class _PrimaryFocusCard extends StatelessWidget {`
- `class _ActiveTimeOrAppCard extends StatelessWidget {`
- `class _ActiveMovementCard extends StatelessWidget {`
- `class _IdleFocusCard extends StatelessWidget {`
- `class _CurrentCommitmentDetailsSection extends StatelessWidget {`
- `class _DetailRow extends StatelessWidget {`
- `class _UpNextSection extends StatelessWidget {`
- `class _TodayFocusSummarySection extends StatelessWidget {`
- `class _ReadOnlySummaryItem extends StatelessWidget {`
### apps\mobile\lib\features\enforcement\presentation\screens\lockdown_screen.dart
- `class LockdownScreen extends ConsumerWidget {`
### apps\mobile\lib\features\enforcement\presentation\screens\restriction_screen.dart
- `class RestrictionScreen extends ConsumerStatefulWidget {`
- `class _RestrictionScreenState extends ConsumerState<RestrictionScreen> {`
- `void initState() {`
- `void dispose() {`
- `void _logDiagnosticBlockEvent() {`
- `void _cancelMpesaWaiting() {`
- `Future<void> _handleOverrideButtonPressed() async {`
- `Future<void> _showMpesaPaymentDialog(TaskEntity? task) async {`
- `void _startMpesaPolling(String transactionId, PaymentRepository paymentRepo) {`
- `Future<void> _executePartialOverride() async {`
- `Future<void> _executeFullOverride() async {`
### apps\mobile\lib\features\enforcement\presentation\widgets\app_selector_widget.dart
- `class ApplicationItem {`
- `class AppSelectorWidget extends ConsumerStatefulWidget {`
- `class _AppSelectorWidgetState extends ConsumerState<AppSelectorWidget> {`
- `void initState() {`
- `void dispose() {`
- `void _togglePackage(String packageName) {`
### apps\mobile\lib\features\enforcement\presentation\widgets\enforcement_health_banner.dart
- `class EnforcementHealthBanner extends ConsumerWidget {`
### apps\mobile\lib\features\movement\data\movement_sensor_service.dart
- `class MovementNativeStateSnapshot {`
- `abstract class MovementSensorService {`
- `Future<bool> isStepCounterAvailable();`
- `Future<bool> hasPermission();`
- `Future<bool> startTracking();`
- `Future<bool> stopTracking();`
- `Future<int?> getCurrentStepCount();`
- `Future<MovementNativeStateSnapshot?> getMovementState();`
- `Future<bool> acknowledgeMovementCompletion(String occurrenceId);`
- `class MethodChannelMovementSensorService implements MovementSensorService {`
- `Future<bool> isStepCounterAvailable() async {`
- `Future<bool> hasPermission() async {`
- `Future<bool> startTracking() async {`
- `Future<bool> stopTracking() async {`
- `Future<int?> getCurrentStepCount() async {`
- `Future<MovementNativeStateSnapshot?> getMovementState() async {`
- `Future<bool> acknowledgeMovementCompletion(String occurrenceId) async {`
### apps\mobile\lib\features\movement\data\movement_session_repository_impl.dart
- `class LocalMovementSessionRepositoryImpl implements MovementSessionRepository {`
- `Future<void> saveCheckpoint(MovementCheckpoint checkpoint) async {`
- `Future<MovementCheckpoint?> getCheckpoint(String occurrenceId) async {`
- `Future<void> clearCheckpoint(String occurrenceId) async {`
- `Future<void> recordCompletion({`
- `Future<CompletionRecordEntity?> getCompletionRecord(`
### apps\mobile\lib\features\movement\domain\entities\movement_checkpoint.dart
- `class MovementCheckpoint {`
- `String toJson() => jsonEncode(toMap());`
- `String toString() {`
### apps\mobile\lib\features\movement\domain\entities\movement_session_status.dart
- `enum MovementSessionStatus {`
- `enum MovementActivityStatus {`
- `enum MovementTaskProgressStatus {`
### apps\mobile\lib\features\movement\domain\entities\movement_task_configuration.dart
- `class MovementTaskConfiguration {`
- `bool isTargetSatisfied({required int currentSteps, int elapsedMinutes = 0}) {`
- `String toJson() => jsonEncode(toMap());`
- `String toString() {`
### apps\mobile\lib\features\movement\domain\repositories\movement_session_repository.dart
- `abstract class MovementSessionRepository {`
- `Future<void> saveCheckpoint(MovementCheckpoint checkpoint);`
- `Future<MovementCheckpoint?> getCheckpoint(String occurrenceId);`
- `Future<void> clearCheckpoint(String occurrenceId);`
- `Future<void> recordCompletion({`
- `Future<CompletionRecordEntity?> getCompletionRecord(String occurrenceId);`
### apps\mobile\lib\features\movement\domain\services\movement_distance_calculator.dart
- `class MovementDistanceCalculator {`
### apps\mobile\lib\features\movement\domain\services\step_tracker_engine.dart
- `class StepTrackerSnapshot {`
- `String toString() {`
- `class StepTrackerEngine {`
- `bool isTargetReached(int targetSteps) {`
- `bool isCounterReset(int currentRawSteps) {`
### apps\mobile\lib\features\movement\presentation\controllers\movement_tracking_controller.dart
- `class MovementTrackingController extends AsyncNotifier<MovementTrackingState>`
- `Future<MovementTrackingState> build() async {`
- `void didChangeAppLifecycleState(AppLifecycleState state) {`
- `Future<bool> _isOccurrenceEligible(String occurrenceId) async {`
- `Future<void> _invalidateIneligibleSession(String occurrenceId) async {`
- `Future<void> startSession({`
- `Future<void> _onRawStepReading(int rawSteps) async {`
- `Future<void> _saveBoundedCheckpoint({`
- `Future<void> _completeSession() async {`
- `Future<void> pauseSession() async {`
- `Future<void> resumeSession() async {`
- `Future<void> stopSession() async {`
- `Future<void> _onNativeStateReceived(`
- `Future<MovementTrackingState> _applyNativeSnapshot(`
- `Future<void> reconcileOnResume() async {`
- `Future<void> reconcileSession({int? newBaselineRawSteps}) async {`
- `Future<void> reconcileInterruptedSession({`
- `void _onSensorError(dynamic error) {`
### apps\mobile\lib\features\movement\presentation\controllers\movement_tracking_state.dart
- `class MovementTrackingState {`
- `String toString() {`
### apps\mobile\lib\features\movement\presentation\screens\movement_progress_screen.dart
- `class MovementProgressScreen extends ConsumerWidget {`
### apps\mobile\lib\features\movement\presentation\widgets\movement_recovery_widget.dart
- `class MovementRecoveryWidget extends StatelessWidget {`
### apps\mobile\lib\features\onboarding\presentation\controllers\onboarding_controller.dart
- `class OnboardingController extends AsyncNotifier<bool> {`
- `Future<bool> build() async {`
- `Future<void> completeOnboarding() async {`
- `Future<void> resetOnboarding() async {`
### apps\mobile\lib\features\onboarding\presentation\screens\onboarding_screen.dart
- `class OnboardingScreen extends ConsumerStatefulWidget {`
- `class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {`
- `void dispose() {`
- `void _onNext() {`
- `void _finishOnboarding() {`
### apps\mobile\lib\features\payments\data\mpesa_service.dart
- `class MpesaPollSuccess extends MpesaPollResult {`
- `class MpesaPollCancelled extends MpesaPollResult {`
- `class MpesaPollInsufficientFunds extends MpesaPollResult {`
- `class MpesaPollTimeout extends MpesaPollResult {`
- `class MpesaPollFailed extends MpesaPollResult {`
- `class MpesaPollPending extends MpesaPollResult {`
- `class MpesaService {`
- `Future<bool> hasInternetConnection() async {`
- `String normalizePhoneNumber(String phone) {`
- `bool isValidKenyanPhoneNumber(String phone) {`
- `String _formatTimestamp(DateTime date) {`
- `Future<String> _getAccessToken() async {`
- `Future<MpesaPollResult> queryStkStatus(String checkoutRequestId) async {`
### apps\mobile\lib\features\payments\data\payment_repository_impl.dart
- `class PaymentRepositoryImpl implements PaymentRepository {`
### apps\mobile\lib\features\payments\domain\entities\payment_transaction.dart
- `enum PaymentStatus {`
- `class PaymentTransaction {`
### apps\mobile\lib\features\payments\domain\repositories\payment_repository.dart
- `enum PaidOverrideType { full, partial }`
### apps\mobile\lib\features\payments\presentation\payment_controller.dart
- `class PaymentController extends Notifier<PaymentState> {`
- `void reset() {`
- `Future<void> recover(String occurrenceId) async {`
- `Future<void> initiate({`
- `Future<void> refreshStatus() async {`
- `Future<void> consumeFull() => _consume(PaidOverrideType.full);`
- `Future<void> consumePartial(DateTime startTime) =>`
- `Future<void> _consume(PaidOverrideType type, [DateTime? startTime]) async {`
- `void _evaluate(PaymentTransaction transaction, int generation) {`
- `void _startPolling(int generation) {`
### apps\mobile\lib\features\payments\presentation\payment_screen.dart
- `class PaymentScreen extends ConsumerStatefulWidget {`
- `class _PaymentScreenState extends ConsumerState<PaymentScreen>`
- `void initState() {`
- `void didChangeAppLifecycleState(AppLifecycleState state) {`
- `void dispose() {`
- `Future<void> _initiate() async {`
- `Future<void> _partial() async {`
- `void _showMessage(String message) => ScaffoldMessenger.of(context)`
### apps\mobile\lib\features\permissions\presentation\controllers\permission_controller.dart
- `class PermissionController`
- `Future<void> refreshStatuses() async {`
- `Future<void> openSettingsFor(String capabilityName) async {`
### apps\mobile\lib\features\permissions\presentation\screens\permission_education_screen.dart
- `class PermissionEducationScreen extends ConsumerStatefulWidget {`
- `class _PermissionEducationScreenState`
- `void initState() {`
- `void dispose() {`
- `void didChangeAppLifecycleState(AppLifecycleState state) {`
### apps\mobile\lib\features\planning\domain\entities\daily_plan_entity.dart
- `class DailyPlanEntity {`
- `String toString() {`
### apps\mobile\lib\features\planning\domain\entities\planning_deadline_config.dart
- `class PlanningDeadlineConfig {`
- `String toString() {`
### apps\mobile\lib\features\planning\domain\entities\planning_status.dart
- `enum PlanningStatus {`
### apps\mobile\lib\features\planning\domain\services\daily_plan_validator.dart
- `class ValidationResult {`
- `class DailyPlanValidator {`
### apps\mobile\lib\features\planning\domain\services\deadline_evaluator.dart
- `class DeadlineEvaluator {`
### apps\mobile\lib\features\planning\presentation\controllers\daily_plan_controller.dart
- `class DailyPlanController extends AsyncNotifier<DailyPlanEntity> {`
- `Future<DailyPlanEntity> build() async {`
- `Future<DailyPlanEntity> _loadDailyPlan(DateTime date) async {`
- `Future<void> markPlanComplete({DateTime? confirmedAt}) async {`
- `Future<void> reconcileState() async {`
- `Future<void> refresh() => reconcileState();`
### apps\mobile\lib\features\planning\presentation\screens\daily_planning_screen.dart
- `class DailyPlanningScreen extends ConsumerWidget {`
- `String _mapStatusToLabel(PlanningStatus status) {`
- `String _mapStatusToDescription(PlanningStatus status) {`
- `class _PlanOccurrenceItem extends ConsumerWidget {`
- `String _formatTime(DateTime time) {`
### apps\mobile\lib\features\schedules\data\repositories\local_schedule_repository_impl.dart
- `class LocalScheduleRepositoryImpl implements ScheduleRepository {`
- `void _validateTemplateDuration(ScheduleTemplateEntity template) {`
- `Future<void> createOneTimeSchedule(`
- `Future<void> createRecurringSchedule(`
- `Future<void> batchInsertOccurrences(`
- `String _formatScheduleTitle(int scheduleNum, DateTime date) {`
- `Future<int> getAllTimeScheduleCount() async {`
- `Future<ScheduleTemplateEntity> getOrCreateDailyScheduleTemplate(`
- `Future<ScheduleTemplateEntity> getTemplateById(String id) async {`
- `Future<ScheduleOccurrenceEntity> getOccurrenceById(String id) async {`
- `Future<void> deletePendingFutureOccurrences(`
- `Future<void> deletePendingFutureOccurrencesForTask(`
- `Future<void> updateRecurringSchedule(`
- `Future<void> updateOccurrence(ScheduleOccurrenceEntity occurrence) async {`
- `Future<void> updateOccurrenceStatus(`
- `Future<ScheduleOccurrenceEntity?> getActiveOccurrenceAt(`
### apps\mobile\lib\features\schedules\domain\entities\schedule_occurrence_entity.dart
- `class ScheduleOccurrenceEntity {`
- `String toString() {`
### apps\mobile\lib\features\schedules\domain\entities\schedule_template_entity.dart
- `class ScheduleTemplateEntity {`
- `String toString() {`
### apps\mobile\lib\features\schedules\domain\repositories\schedule_repository.dart
- `abstract class ScheduleRepository {`
- `Future<void> createOneTimeSchedule(`
- `Future<void> createRecurringSchedule(`
- `Future<void> batchInsertOccurrences(`
- `Future<ScheduleTemplateEntity> getTemplateById(String id);`
- `Future<int> getAllTimeScheduleCount();`
- `Future<ScheduleTemplateEntity> getOrCreateDailyScheduleTemplate(`
- `Future<ScheduleOccurrenceEntity> getOccurrenceById(String id);`
- `Future<void> deletePendingFutureOccurrences(`
- `Future<void> deletePendingFutureOccurrencesForTask(`
- `Future<void> updateRecurringSchedule(ScheduleTemplateEntity updatedTemplate);`
- `Future<void> updateOccurrence(ScheduleOccurrenceEntity occurrence);`
- `Future<void> updateOccurrenceStatus(String occurrenceId, String status);`
- `Future<ScheduleOccurrenceEntity?> getActiveOccurrenceAt(DateTime timestamp);`
### apps\mobile\lib\features\schedules\domain\services\conflict_detector_service.dart
- `class ConflictDetectorService {`
- `Future<String?> checkConflict({`
- `Future<String?> checkTemplateConflicts({`
### apps\mobile\lib\features\schedules\domain\services\schedule_edit_service.dart
- `class ScheduleEditService {`
- `Future<void> updateRecurringSchedule({`
### apps\mobile\lib\features\schedules\domain\services\schedule_generator_service.dart
- `class ScheduleGeneratorService {`
### apps\mobile\lib\features\schedules\presentation\controllers\agenda_controller.dart
- `class RecurringScheduleItem {`
- `class RecurringAgendaController`
- `Future<void> refresh() async {`
- `class AgendaController extends AsyncNotifier<List<ScheduleOccurrenceEntity>> {`
- `Future<void> refresh() async {`
- `Future<TaskEntity?> getTaskForOccurrence(String templateId) async {`
### apps\mobile\lib\features\schedules\presentation\controllers\schedule_form_controller.dart
- `class ScheduleFormController extends AsyncNotifier<void> {`
- `void build() {`
- `Future<void> submitOneTimeSchedule({`
- `Future<void> submitRecurringSchedule({`
- `Future<void> _syncPostScheduleMutation() async {`
### apps\mobile\lib\features\schedules\presentation\screens\agenda_screen.dart
- `class AgendaScreen extends ConsumerWidget {`
- `class _AgendaHeader extends StatelessWidget {`
- `class _AgendaSummaryCard extends StatelessWidget {`
- `class _MetricItem extends StatelessWidget {`
- `class _RecurringScheduleCard extends StatelessWidget {`
- `class _DayChip extends StatelessWidget {`
- `String _formatNextSession(DateTime nextOcc, DateTime now) {`
### apps\mobile\lib\features\schedules\presentation\screens\one_time_schedule_screen.dart
- `class OneTimeScheduleScreen extends ConsumerStatefulWidget {`
- `class _OneTimeScheduleScreenState extends ConsumerState<OneTimeScheduleScreen> {`
- `void initState() {`
- `String _formatTimeOfDay(TimeOfDay time) {`
- `String _formatDate(DateTime date) {`
- `Future<void> _pickDate() async {`
- `Future<void> _pickStartTime() async {`
- `Future<void> _pickEndTime() async {`
- `Future<void> _submitSchedule() async {`
### apps\mobile\lib\features\schedules\presentation\screens\recurring_schedule_screen.dart
- `class RecurringScheduleScreen extends ConsumerStatefulWidget {`
- `class _RecurringScheduleScreenState`
- `void initState() {`
- `String _formatTimeOfDay(TimeOfDay time) {`
- `Future<void> _pickStartTime() async {`
- `Future<void> _pickEndTime() async {`
- `Future<void> _submitSchedule() async {`
### apps\mobile\lib\features\schedules\presentation\screens\schedule_detail_screen.dart
- `class ScheduleDetailScreen extends ConsumerWidget {`
- `String _formatWeekdays(List<int> rules) {`
- `String _formatTime(DateTime time) {`
- `class _DetailRow extends StatelessWidget {`
### apps\mobile\lib\features\settings\presentation\account_lifecycle_section.dart
- `class AccountLifecycleSection extends ConsumerWidget {`
- `Future<void> _confirmAndDeleteAccount(`
### apps\mobile\lib\features\settings\presentation\appearance_settings_section.dart
- `class AppearanceSettingsSection extends ConsumerWidget {`
### apps\mobile\lib\features\settings\presentation\deadline_settings_section.dart
- `class DeadlineSettingsSection extends ConsumerWidget {`
- `String _formatTime(TimeOfDay time) {`
### apps\mobile\lib\features\settings\presentation\settings_screen.dart
- `class SettingsScreen extends ConsumerWidget {`
- `class _SettingsHeader extends StatelessWidget {`
- `class _ProtectionPermissionsSection extends StatelessWidget {`
- `class _DeveloperDiagnosticsSection extends StatelessWidget {`
- `class _AboutSection extends ConsumerStatefulWidget {`
- `class _AboutSectionState extends ConsumerState<_AboutSection> {`
- `void _handleVersionTap() {`
### apps\mobile\lib\features\settings\presentation\controllers\deadline_settings_controller.dart
- `class DeadlineSettingsController`
- `Future<PlanningDeadlineConfig?> build() async {`
- `String _resolveLocalTimezone() {`
### apps\mobile\lib\features\sync\data\datasources\sync_remote_data_source.dart
- `abstract class SyncRemoteDataSource {`
- `class SyncRemoteDataSourceImpl implements SyncRemoteDataSource {`
### apps\mobile\lib\features\sync\data\models\sync_request_dto.dart
- `class SyncRequestDto {`
### apps\mobile\lib\features\sync\data\models\sync_response_dto.dart
- `class SyncDeltasDto {`
- `class SyncRejectedDto {`
- `class SyncResponseDto {`
### apps\mobile\lib\features\sync\data\services\sync_coordinator_service.dart
- `class SyncCoordinatorService {`
- `Future<void> Function(Duration)? delayFn,`
- `Future<String> queueMutation({`
- `Future<int> getPendingCount() async {`
- `Future<bool> _acquireSyncLease(String owner) async {`
- `Future<void> _releaseSyncLease(String owner) async {`
- `Future<void> _recordAttempt(List<SyncMutation> mutations) async {`
- `Future<void> _applySyncSuccess(SyncResponseDto response) async {`
### apps\mobile\lib\features\sync\domain\entities\sync_conflict.dart
- `class SyncConflict {`
### apps\mobile\lib\features\sync\domain\entities\sync_mutation.dart
- `enum SyncEntityType {`
- `enum SyncAction {`
- `class SyncMutation {`
### apps\mobile\lib\features\sync\domain\entities\sync_state.dart
- `enum SyncStatus {`
- `class SyncState {`
- `String toString() =>`
### apps\mobile\lib\features\sync\presentation\controllers\sync_state_controller.dart
- `class SyncStateController extends Notifier<SyncState> {`
- `Future<void> _initializeAsync() async {`
- `Future<String> queueMutation({`
- `Future<void> triggerSync({int maxRetries = 3}) async {`
- `Future<void> retryFailedSync() async {`
### apps\mobile\lib\features\sync\presentation\services\sync_lifecycle_coordinator.dart
- `void syncWorkmanagerCallbackDispatcher() {`
- `class SyncLifecycleCoordinator with WidgetsBindingObserver {`
- `void initialize() {`
- `Future<void> _registerBackgroundSync() async {`
- `void didChangeAppLifecycleState(AppLifecycleState state) {`
- `Future<bool> triggerSync({String reason = 'manual'}) async {`
- `void dispose() {`
### apps\mobile\lib\features\tasks\data\repositories\local_task_repository_impl.dart
- `class LocalTaskRepositoryImpl implements TaskRepository {`
- `void _validateDuration(TaskEntity task) {`
- `Future<void> createTask(TaskEntity task) async {`
- `Future<TaskEntity> getTaskById(String id) async {`
- `Future<void> updateTask(TaskEntity task) async {`
- `Future<void> deleteTask(String id) async {`
- `Future<void> createTaskWithOverride(`
### apps\mobile\lib\features\tasks\data\services\task_notification_service.dart
- `class TaskNotificationService {`
- `Future<void> _configureLocalTimeZone() async {`
- `Future<void> initialize() async {`
- `Future<bool> requestPermissions() async {`
- `void _ensureTimeZonesInitialized() {`
- `Future<void> scheduleTaskWarningNotification(`
- `Future<void> scheduleTaskStartNotification(`
- `Future<void> cancelTaskNotification(`
- `int generateNotificationId(String taskId) {`
- `int generateStartNotificationId(String taskId) {`
### apps\mobile\lib\features\tasks\domain\entities\completion_record_entity.dart
- `enum CompletionStatus {`
- `class CompletionRecordEntity {`
- `String toString() {`
### apps\mobile\lib\features\tasks\domain\entities\task_entity.dart
- `enum TaskType {`
- `enum TaskLifecycleState {`
- `class TaskEntity {`
- `String toString() {`
### apps\mobile\lib\features\tasks\domain\repositories\task_repository.dart
- `abstract class TaskRepository {`
- `Future<void> createTask(TaskEntity task);`
- `Future<TaskEntity> getTaskById(String id);`
- `Future<void> updateTask(TaskEntity task);`
- `Future<void> deleteTask(String id);`
- `Future<void> createTaskWithOverride(`
### apps\mobile\lib\features\tasks\presentation\controllers\schedule_folder_controller.dart
- `enum ScheduleLifecycleState {`
- `class ScheduleFolderEntity {`
### apps\mobile\lib\features\tasks\presentation\controllers\task_list_controller.dart
- `class TaskListController extends AsyncNotifier<List<TaskEntity>> {`
- `Future<void> loadTasks() async {`
- `Future<void> refreshSilently() async {`
- `Future<void> addTask(`
- `Future<void> updateTask(TaskEntity updatedTask) async {`
- `Future<void> _syncPostTaskMutation() async {`
- `Future<void> archiveTask(String id) async {`
- `Future<void> deleteTask(String id) async {`
- `Future<void> toggleTaskCompletion(String id) async {`
### apps\mobile\lib\features\tasks\presentation\screens\task_form_screen.dart
- `class TaskFormScreen extends ConsumerStatefulWidget {`
- `class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {`
- `void initState() {`
- `void dispose() {`
- `void _validateSelectedDuration() {`
- `String _formatTimeOfDay12(TimeOfDay time) {`
- `String _formatTimeOfDay24(TimeOfDay time) {`
- `String _calculateEndTimeDisplay() {`
- `String _calculateEstimatedDistanceDisplay() {`
- `Future<void> _loadExistingTask() async {`
- `bool _hasVisibleTargetStepsField() {`
- `void _clearRequirementErrorIfSatisfied() {`
- `Future<void> _saveTask() async {`
### apps\mobile\lib\features\tasks\presentation\screens\task_list_screen.dart
- `class TaskListScreen extends ConsumerWidget {`
### apps\mobile\lib\shared\layout\keyboard_dismiss_wrapper.dart
- `class KeyboardDismissWrapper extends StatelessWidget {`
### apps\mobile\lib\shared\layout\responsive_layout.dart
- `class ResponsiveLayout extends StatelessWidget {`
### apps\mobile\lib\shared\theme\theme_controller.dart
- `class ThemeController extends AsyncNotifier<Color> {`
- `Future<Color> build() async {`
- `void previewAccentColor(Color color) {`
- `Future<void> updateAccentColor(Color color) async {`
### apps\mobile\lib\shared\widgets\app_button.dart
- `enum AppButtonVariant { primary, secondary, text, destructive }`
- `class AppButton extends StatelessWidget {`
### apps\mobile\lib\shared\widgets\app_card.dart
- `class AppCard extends StatelessWidget {`
### apps\mobile\lib\shared\widgets\app_shell_scaffold.dart
- `class AppShellScaffold extends StatelessWidget {`
- `void _onDestinationSelected(int index) {`
### apps\mobile\lib\shared\widgets\app_state_views.dart
- `class AppLoadingState extends StatelessWidget {`
- `class AppEmptyState extends StatelessWidget {`
- `class AppErrorState extends StatelessWidget {`
### apps\mobile\lib\shared\widgets\app_text_field.dart
- `class AppTextField extends StatelessWidget {`
### apps\mobile\lib\shared\widgets\confirmation_dialog.dart
- `Future<bool?> showConfirmationDialog({`
### apps\mobile\lib\shared\widgets\section_heading.dart
- `class SectionHeading extends StatelessWidget {`
### apps\mobile\lib\shared\widgets\spatial_theme_gradient_slider.dart
- `class SpatialThemeGradientSlider extends StatefulWidget {`
- `class _SpatialThemeGradientSliderState`
- `void initState() {`
- `void didUpdateWidget(covariant SpatialThemeGradientSlider oldWidget) {`
- `void _handlePositionUpdate(`
- `void _stepPosition(double delta) {`
### apps\mobile\lib\shared\widgets\status_indicator.dart
- `enum StatusType {`
- `class StatusIndicator extends StatelessWidget {`
### apps\mobile\lib\shared\widgets\weekday_selector.dart
- `class WeekdayItem {`
- `class WeekdaySelector extends StatelessWidget {`
- `void _toggleDay(int day) {`

