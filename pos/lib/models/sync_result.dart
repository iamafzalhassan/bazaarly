class SyncResult {
  final bool hasNumberClash;
  final bool isRevoked;
  final bool isSuspended;

  final int pulled;
  final int pushed;

  const SyncResult({this.hasNumberClash = false, required this.isRevoked, this.isSuspended = false, required this.pulled, required this.pushed});
}

class CloudDevice {
  final bool isRevoked;

  final String id;
  final String name;

  final DateTime lastSeen;

  const CloudDevice({required this.isRevoked, required this.id, required this.name, required this.lastSeen});
}
