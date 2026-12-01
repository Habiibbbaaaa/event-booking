import 'package:booking/core/di/app_constants.dart';
import 'package:booking/core/di/local_storage.dart';
import 'package:booking/core/di/service_locator.dart';
import 'package:booking/core/networking/api_constants.dart';
import 'package:dio/dio.dart';

class UserSessionService {
  static const String _keyUserName = 'user_full_name';
  static const String _keyUserEmail = 'user_email';
  static const String _keyUserUid = 'user_uid';

  final LocalStorage _localStorage;
  final Dio _dio;

  UserSessionService({
    LocalStorage? localStorage,
    Dio? dio,
  })  : _localStorage = localStorage ?? getIt<LocalStorage>(),
        _dio = dio ?? Dio(BaseOptions(baseUrl: ApiConstants.baseUrl));

  Future<void> saveRegisteredUser({
    required String name,
    required String email,
    String? uid,
  }) async {
    await _localStorage.setString(_keyUserName, name.trim());
    await _localStorage.setString(_keyUserEmail, email.trim());
    if (uid != null && uid.isNotEmpty) {
      await _localStorage.setString(_keyUserUid, uid);
    }
  }

  Future<String?> getUserName() async {
    final name = await _localStorage.getString(_keyUserName);
    if (name != null && name.trim().isNotEmpty) {
      return name.trim();
    }
    return null;
  }

  Future<String?> getUserUid() async {
    final cachedUid = await _localStorage.getString(_keyUserUid);
    if (cachedUid != null && cachedUid.isNotEmpty) {
      return cachedUid;
    }

    final token = await _localStorage.getString(AppConstants.token);
    if (token == null || token.isEmpty) return null;

    try {
      final response = await _dio.get(
        '/auth/v1/user',
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'apikey': ApiConstants.publishableKey,
          },
        ),
      );

      final data = response.data;
      if (data is Map<String, dynamic>) {
        final id = data['id']?.toString();
        final email = data['email']?.toString();
        final metaName = data['user_metadata'] is Map
            ? (data['user_metadata']['name'] ??
                    data['user_metadata']['full_name'])
                ?.toString()
            : null;

        if (id != null && id.isNotEmpty) {
          await _localStorage.setString(_keyUserUid, id);
        }
        if (email != null && email.isNotEmpty) {
          await _localStorage.setString(_keyUserEmail, email);
        }
        final currentName = await getUserName();
        if ((currentName == null || currentName.isEmpty) &&
            metaName != null &&
            metaName.trim().isNotEmpty) {
          await _localStorage.setString(_keyUserName, metaName.trim());
        }

        return id;
      }
    } catch (_) {}

    return null;
  }

  // Future<void> clearSession() async {
  //   await _localStorage.remove(_keyUserName);
  //   await _localStorage.remove(_keyUserEmail);
  //   await _localStorage.remove(_keyUserUid);
  //   await _localStorage.remove(AppConstants.token);
  // }
}
