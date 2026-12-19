enum UserRole { farmer, expert, admin }

extension UserRoleLabel on UserRole {
  String get label => switch (this) {
        UserRole.farmer => 'Farmer',
        UserRole.expert => 'Agri-expert',
        UserRole.admin => 'Administrator',
      };

  static UserRole parse(Object? value) => UserRole.values.firstWhere(
        (role) => role.name == value,
        orElse: () => UserRole.farmer,
      );
}

class AppUser {
  const AppUser(
      {required this.id,
      required this.email,
      required this.name,
      required this.role});

  final String id;
  final String email;
  final String name;
  final UserRole role;
}
