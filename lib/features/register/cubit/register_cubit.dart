import 'package:booking/core/di/user_session_service.dart';
import 'package:booking/core/networking/api_result.dart';
import 'package:booking/features/register/data/repo/register_repo.dart';
import 'package:booking/features/register/data/repo/register_request_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'register_state.dart';

class RegisterCubit extends Cubit<RegisterState> {
  final RegisterRepo _registerRepo;
  final UserSessionService _userSessionService;

  RegisterCubit(
    this._registerRepo, {
    UserSessionService? userSessionService,
  })  : _userSessionService = userSessionService ?? UserSessionService(),
        super(RegisterInitial());

  Future<void> register(RegisterRequestModel registerModel) async {
    emit(RegisterLoading());

    final result = await _registerRepo.register(registerModel);

    if (result is Success) {
      String? uid;
      if (result.data is Map<String, dynamic>) {
        uid = result.data['id']?.toString() ??
            result.data['user']?['id']?.toString();
      }

      await _userSessionService.saveRegisteredUser(
        name: registerModel.name,
        email: registerModel.email,
        uid: uid,
      );

      emit(RegisterSuccess());
    } else if (result is ApiError) {
      final errorModel = (result).apiErrorModel;
      emit(RegisterError(errorModel.message ?? 'An error occurred'));
    }
  }
}
