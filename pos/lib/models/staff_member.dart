import 'staff_role.dart';

class StaffMember {
  static const StaffMember owner = StaffMember(isActive: true, id: 'owner', name: 'OWNER', role: StaffRole.owner);

  final bool isActive;

  final String id;
  final String name;

  final StaffRole role;

  const StaffMember({required this.isActive, required this.id, required this.name, required this.role});

  StaffMember withActive(bool value) => StaffMember(isActive: value, id: id, name: name, role: role);
}
