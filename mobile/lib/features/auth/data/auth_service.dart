import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../settings/data/settings_repository.dart';

class AuthService {
  AuthService(this._db, this._settingsRepo);

  final AppDatabase _db;
  final SettingsRepository _settingsRepo;

  Stream<List<UserAccount>> watchAllAccounts() {
    return (_db.select(_db.userAccounts)
          ..where((u) => u.isActive.equals(1))
          ..orderBy([(u) => OrderingTerm.asc(u.createdAt)]))
        .watch();
  }

  Future<List<UserAccount>> getAllAccounts() {
    return (_db.select(_db.userAccounts)
          ..where((u) => u.isActive.equals(1))
          ..orderBy([(u) => OrderingTerm.asc(u.createdAt)]))
        .get();
  }

  Stream<UserAccount?> watchActiveAccount() {
    return _settingsRepo.watchSettings().asyncMap((settings) async {
      if (settings.activeUserId.isEmpty) return null;
      return (_db.select(_db.userAccounts)
            ..where((u) => u.userId.equals(settings.activeUserId)))
          .getSingleOrNull();
    });
  }

  static String _generateSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String hashPassword(String password, String salt) {
    final bytes = utf8.encode('$salt::$password');
    return sha256.convert(bytes).toString();
  }

  /// Creates a local user profile with User ID + salted password hash and logs in.
  Future<UserAccount> createProfile({
    required String userId,
    required String displayName,
    required String password,
    String shopName = '',
    String phone = '',
    String? avatarPath,
  }) async {
    final cleanUserId = userId.trim().toLowerCase();
    final cleanName = displayName.trim();
    if (cleanUserId.length < 3) {
      throw const AppException(
        'INVALID_USER_ID',
        'User ID must be at least 3 characters',
      );
    }
    if (cleanName.isEmpty) {
      throw const AppException('INVALID_NAME', 'Full name is required');
    }
    if (password.length < 4) {
      throw const AppException(
        'WEAK_PASSWORD',
        'Password must be at least 4 characters',
      );
    }

    final existing = await (_db.select(
      _db.userAccounts,
    )..where((u) => u.userId.equals(cleanUserId))).getSingleOrNull();
    if (existing != null) {
      throw const AppException(
        'USER_EXISTS',
        'That User ID already exists. Try logging in.',
      );
    }

    final salt = _generateSalt();
    final hash = hashPassword(password, salt);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;

    final id = await _db.transaction(() async {
      final insertedId = await _db
          .into(_db.userAccounts)
          .insert(
            UserAccountsCompanion.insert(
              userId: cleanUserId,
              displayName: cleanName,
              shopName: Value(shopName.trim()),
              phone: Value(phone.trim()),
              passwordHash: hash,
              passwordSalt: salt,
              avatarPath: Value(avatarPath),
              isActive: const Value(1),
              createdAt: now,
            ),
          );
      await _settingsRepo.updateKey('active_user_id', cleanUserId);
      if (shopName.trim().isNotEmpty) {
        final current = await _settingsRepo.getSettings();
        if (current.businessName == 'Wholesale Manager') {
          await _settingsRepo.updateKey('business_name', shopName.trim());
        }
      }
      return insertedId;
    });

    return (_db.select(
      _db.userAccounts,
    )..where((u) => u.id.equals(id))).getSingle();
  }

  /// Signs in locally using User ID + password.
  Future<UserAccount> login({
    required String userId,
    required String password,
  }) async {
    final cleanUserId = userId.trim().toLowerCase();
    if (cleanUserId.isEmpty || password.isEmpty) {
      throw const AppException(
        'EMPTY_CREDENTIALS',
        'Enter both User ID and password',
      );
    }

    final account =
        await (_db.select(_db.userAccounts)..where(
              (u) => u.userId.equals(cleanUserId) & u.isActive.equals(1),
            ))
            .getSingleOrNull();
    if (account == null) {
      throw const AppException('USER_NOT_FOUND', 'Account not found');
    }

    final computed = hashPassword(password, account.passwordSalt);
    if (computed != account.passwordHash) {
      throw const AppException('WRONG_PASSWORD', 'Incorrect password');
    }

    await _settingsRepo.updateKey('active_user_id', cleanUserId);
    return account;
  }

  Future<void> logout() async {
    await _settingsRepo.updateKey('active_user_id', '');
  }

  Future<void> updateProfile({
    required int accountId,
    required String displayName,
    String shopName = '',
    String phone = '',
    String? avatarPath,
  }) async {
    final cleanName = displayName.trim();
    if (cleanName.isEmpty) {
      throw const AppException('INVALID_NAME', 'Name is required');
    }
    await (_db.update(
      _db.userAccounts,
    )..where((u) => u.id.equals(accountId))).write(
      UserAccountsCompanion(
        displayName: Value(cleanName),
        shopName: Value(shopName.trim()),
        phone: Value(phone.trim()),
        avatarPath: avatarPath != null
            ? Value(avatarPath)
            : const Value.absent(),
      ),
    );
  }

  Future<void> changePassword({
    required int accountId,
    required String currentPassword,
    required String newPassword,
  }) async {
    if (newPassword.length < 4) {
      throw const AppException(
        'WEAK_PASSWORD',
        'New password must be at least 4 characters',
      );
    }
    final account = await (_db.select(
      _db.userAccounts,
    )..where((u) => u.id.equals(accountId))).getSingle();
    if (hashPassword(currentPassword, account.passwordSalt) !=
        account.passwordHash) {
      throw const AppException(
        'WRONG_PASSWORD',
        'Current password is incorrect',
      );
    }
    final salt = _generateSalt();
    final hash = hashPassword(newPassword, salt);
    await (_db.update(
      _db.userAccounts,
    )..where((u) => u.id.equals(accountId))).write(
      UserAccountsCompanion(
        passwordSalt: Value(salt),
        passwordHash: Value(hash),
      ),
    );
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(
    ref.watch(appDatabaseProvider),
    ref.watch(settingsRepositoryProvider),
  );
});

final userAccountsProvider = StreamProvider<List<UserAccount>>((ref) {
  return ref.watch(authServiceProvider).watchAllAccounts();
});

final activeAccountProvider = StreamProvider<UserAccount?>((ref) {
  return ref.watch(authServiceProvider).watchActiveAccount();
});
