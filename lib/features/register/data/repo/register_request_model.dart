class RegisterRequestModel {
  String email;
  String password;
  final String name;

  RegisterRequestModel({
    required this.email,
    required this.password,
    required this.name,
  });

  Map<String, dynamic> toJson() => {
        'email': email,
        'password': password,
        'name': name,
      };
}
  //هاخد فيه الداتا الي اليوزر هيبعتها 