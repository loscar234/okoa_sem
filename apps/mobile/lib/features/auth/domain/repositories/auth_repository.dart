import '../../../../core/utilities/result.dart';
import '../entities/user_entity.dart';

/// Abstract domain repository defining the contract for student authentication and session management.
abstract class AuthRepository {
  /// Authenticates a user with their [email] and [password].
  Future<Result<UserEntity>> login({
    required String email,
    required String password,
  });

  /// Registers a new student account with [email], [password], and [displayName].
  Future<Result<UserEntity>> register({
    required String email,
    required String password,
    required String displayName,
  });

  /// Retrieves the currently authenticated user from local storage or cloud profile.
  Future<Result<UserEntity?>> getCurrentUser();

  /// Logs out the user and clears stored authentication credentials.
  Future<Result<void>> logout();

  /// Permanently deletes the student account and cascades cloud records.
  Future<Result<void>> deleteAccount();
}
