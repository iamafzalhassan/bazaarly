class AdminAccount {
  final String email;
  final String userId;

  final DateTime addedAt;

  const AdminAccount({required this.email, required this.userId, required this.addedAt});

  factory AdminAccount.fromJson(Map<String, dynamic> json) => AdminAccount(email: json['email'] as String? ?? '', userId: json['user_id'] as String? ?? '', addedAt: DateTime.tryParse(json['added_at'] as String? ?? '')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0));
}
