import '../../../models/sync_result.dart';

class CloudState {
  static const CloudState initial = CloudState(isConnected: false, isRevoked: false, isSuspended: false, isSyncing: false, devices: <CloudDevice>[]);

  final bool isConnected;
  final bool isRevoked;
  final bool isSuspended;
  final bool isSyncing;

  final String? email;
  final String? error;

  final List<CloudDevice> devices;

  final DateTime? lastSyncAt;
  final DateTime? paidUntil;

  const CloudState({required this.isConnected, required this.isRevoked, required this.isSuspended, required this.isSyncing, this.email, this.error, required this.devices, this.lastSyncAt, this.paidUntil});

  bool get isOverdue {
    final DateTime? until = paidUntil;
    if (until == null) return false;
    final DateTime now = DateTime.now();
    return until.isBefore(DateTime(now.year, now.month, now.day));
  }

  CloudState copyWith({
    bool clearError = false,
    bool clearPaidUntil = false,
    bool? isConnected,
    bool? isRevoked,
    bool? isSuspended,
    bool? isSyncing,
    String? email,
    String? error,
    List<CloudDevice>? devices,
    DateTime? lastSyncAt,
    DateTime? paidUntil,
  }) => CloudState(
    isConnected: isConnected ?? this.isConnected,
    isRevoked: isRevoked ?? this.isRevoked,
    isSuspended: isSuspended ?? this.isSuspended,
    isSyncing: isSyncing ?? this.isSyncing,
    email: email ?? this.email,
    error: clearError ? null : error ?? this.error,
    devices: devices ?? this.devices,
    lastSyncAt: lastSyncAt ?? this.lastSyncAt,
    paidUntil: clearPaidUntil ? null : paidUntil ?? this.paidUntil,
  );
}
