import '../../core/constants/app_config.dart';
import '../../models/admin_account.dart';
import '../../models/day_sales.dart';
import '../../models/shop.dart';
import '../../models/shop_payment.dart';
import '../../models/shop_status.dart';
import '../../models/tablet.dart';
import '../sources/session_store.dart';
import '../sources/supabase_source.dart';

class AdminRepository {
  static const int paymentLimit = 5000;

  final SessionStore _store;

  final SupabaseSource _supabase;

  Future<SupabaseSession>? _refreshing;

  void Function()? onSessionLost;

  AdminRepository(this._store, this._supabase);

  String get _anonKey => AppConfig.supabaseAnonKey;
  String get _url => AppConfig.supabaseUrl;

  Future<void> addAdmin(String email) => _call((SupabaseSession session) => _rpc(session, 'admin_add_admin', <String, Object?>{'p_email': email.trim()}));

  Future<List<AdminAccount>> readAdmins() => _call((SupabaseSession session) async {
    final Object? rows = await _rpc(session, 'admin_admins');
    return (rows as List<dynamic>? ?? <dynamic>[]).map((dynamic row) => AdminAccount.fromJson(row as Map<String, dynamic>)).toList();
  });

  Future<List<ShopPayment>> readPayments({DateTime? from, String? shopId}) => _call((SupabaseSession session) async {
    final String since = from == null ? '' : '&created_at=gte.${Uri.encodeQueryComponent(from.toUtc().toIso8601String())}';
    final String shop = shopId == null ? '' : '&shop_id=eq.$shopId';
    final List<Map<String, dynamic>> rows = await _supabase.select(anonKey: _anonKey, path: 'shop_payments?select=*$since$shop&order=created_at.desc&limit=$paymentLimit', session: session, url: _url);
    return rows.map(ShopPayment.fromJson).toList();
  });

  Future<List<DaySales>> readShopSales(String shopId, {required int days}) => _call((SupabaseSession session) async {
    final Object? rows = await _rpc(session, 'admin_shop_sales', <String, Object?>{'p_days': days, 'p_shop': shopId});
    return (rows as List<dynamic>? ?? <dynamic>[]).map((dynamic row) => DaySales.fromJson(row as Map<String, dynamic>)).toList();
  });

  Future<List<Shop>> readShops() => _call((SupabaseSession session) async {
    final Object? rows = await _rpc(session, 'admin_shops');
    return (rows as List<dynamic>? ?? <dynamic>[]).map((dynamic row) => Shop.fromJson(row as Map<String, dynamic>)).toList();
  });

  Future<List<Tablet>> readTablets() => _call((SupabaseSession session) async {
    final List<Map<String, dynamic>> rows = await _supabase.select(anonKey: _anonKey, path: 'devices?select=*&order=last_seen.desc', session: session, url: _url);
    return rows.map(Tablet.fromJson).toList();
  });

  Future<DateTime?> recordPayment(String shopId, {required int amountCents, required String method, required int months, required String note, required String requestId}) => _call((SupabaseSession session) async {
    final Object? until = await _rpc(session, 'admin_record_payment', <String, Object?>{'p_amount_cents': amountCents, 'p_method': method, 'p_months': months, 'p_note': note, 'p_request_id': requestId, 'p_shop': shopId});
    return until is String ? DateTime.tryParse(until) : null;
  });

  Future<void> removeAdmin(String userId) => _call((SupabaseSession session) => _rpc(session, 'admin_remove_admin', <String, Object?>{'p_user': userId}));

  Future<String?> restore() async {
    final SupabaseSession? stored = await _store.read();
    if (stored == null || !AppConfig.hasSupabase) return null;
    try {
      final SupabaseSession session = await _fresh();
      if (!await _isAdmin(session)) {
        await _store.clear();
        return null;
      }
      return session.email;
    } on SupabaseException {
      await _store.clear();
      return null;
    }
  }

  Future<void> savePlan(String shopId, {required int monthlyFeeCents, required String note, required String plan}) => _call((SupabaseSession session) => _rpc(session, 'admin_save_plan', <String, Object?>{'p_monthly_fee_cents': monthlyFeeCents, 'p_note': note, 'p_plan': plan, 'p_shop': shopId}));

  Future<void> setStatus(String shopId, ShopStatus status) => _call((SupabaseSession session) => _rpc(session, 'admin_set_status', <String, Object?>{'p_shop': shopId, 'p_status': status.name}));

  Future<void> setTabletLock(Tablet tablet, {required bool isLocked}) => _call((SupabaseSession session) => _rpc(session, 'admin_set_tablet_lock', <String, Object?>{'p_device': tablet.id, 'p_locked': isLocked, 'p_shop': tablet.shopId}));

  Future<String> signIn({required String email, required String password}) async {
    if (!AppConfig.hasSupabase) throw const SupabaseException(0, 'The Supabase URL and key are missing. Start the app with --dart-define-from-file=config/supabase.json.');
    final SupabaseSession session = await _supabase.signIn(anonKey: _anonKey, email: email.trim(), password: password, url: _url);
    if (!await _isAdmin(session)) throw const SupabaseException(403, 'This account is not a Bazaarly platform admin.');
    await _store.write(session);
    return session.email;
  }

  Future<void> signOut() => _store.clear();

  Future<T> _call<T>(Future<T> Function(SupabaseSession session) action) async {
    final SupabaseSession session = await _fresh();
    try {
      return await action(session);
    } on SupabaseException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) await _lose();
      rethrow;
    }
  }

  Future<SupabaseSession> _fresh() async {
    final SupabaseSession? stored = await _store.read();
    if (stored == null) {
      await _lose();
      throw const SupabaseException(401, 'Your session ended. Sign in again.');
    }
    if (!stored.isExpiring) return stored;
    return _refreshing ??= _refresh(stored).whenComplete(() => _refreshing = null);
  }

  Future<SupabaseSession> _refresh(SupabaseSession stored) async {
    try {
      final SupabaseSession refreshed = await _supabase.refresh(anonKey: _anonKey, session: stored, url: _url);
      await _store.write(refreshed);
      return refreshed;
    } on SupabaseException catch (error) {
      if (error.statusCode >= 400 && error.statusCode < 500) {
        await _lose();
        throw const SupabaseException(401, 'Your session ended. Sign in again.');
      }
      rethrow;
    }
  }

  Future<void> _lose() async {
    await _store.clear();
    onSessionLost?.call();
  }

  Future<Object?> _rpc(SupabaseSession session, String function, [Map<String, Object?> params = const <String, Object?>{}]) => _supabase.rpc(anonKey: _anonKey, function: function, params: params, session: session, url: _url);

  Future<bool> _isAdmin(SupabaseSession session) async => await _rpc(session, 'is_platform_admin') == true;
}
