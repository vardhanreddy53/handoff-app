import '../core/errors/app_exception.dart';
import '../core/utils/validators.dart';
import '../data/models/browse_sort.dart';
import '../data/models/request_sort.dart';
import '../data/models/user.dart';
import '../data/repositories/user_repository.dart';

/// Profile setup after the first sign-in (FR-38), editing the profile, and
/// alert settings (FR-4).
///
/// Not yet here: profile photos (needs PhotoStorage from the listing work) and
/// asking the phone for push permission (needs NotificationService, Sprint 4).
class ProfileService {
  ProfileService({required this._users});

  final UserRepository _users;

  Future<User> completeProfile({
    required String userId,
    required String name,
    String? phone,
    required bool pushEnabled,
  }) async {
    _validate(name, phone);
    final user = await _load(userId);
    user.completeProfile(name, user.photoUrl, phone, pushEnabled);
    await _users.update(user);
    return user;
  }

  Future<User> updateProfile({required String userId, required String name, String? phone}) async {
    _validate(name, phone);
    final user = await _load(userId);
    user.updateProfile(name, user.photoUrl, phone);
    await _users.update(user);
    return user;
  }

  Future<User> updateAlertSettings(String userId, NotificationPreferences prefs) async {
    final user = await _load(userId);
    user.notificationPrefs = prefs;
    await _users.update(user);
    return user;
  }

  /// Remembers the Browse sort, or forgets it when [sort] is null (FR-17).
  Future<User> saveBrowseSort(String userId, BrowseSort? sort) async {
    final user = await _load(userId);
    user.savedBrowseSort = sort;
    await _users.update(user);
    return user;
  }

  /// Remembers the Requests sort, or forgets it when [sort] is null (FR-17).
  Future<User> saveRequestSort(String userId, RequestSort? sort) async {
    final user = await _load(userId);
    user.savedRequestSort = sort;
    await _users.update(user);
    return user;
  }

  Future<User> _load(String userId) async {
    final user = await _users.getById(userId);
    if (user == null) {
      throw const AppException('We couldn\'t find your profile. Sign in again.', kind: AppErrorKind.notFound);
    }
    return user;
  }

  static void _validate(String name, String? phone) {
    final error = Validators.displayName(name) ?? Validators.optionalPhone(phone);
    if (error != null) throw AppException(error, kind: AppErrorKind.validation);
  }
}
