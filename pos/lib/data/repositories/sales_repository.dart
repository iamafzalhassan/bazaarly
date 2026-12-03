import 'dart:convert';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../../core/extensions/number_formatting.dart';
import '../../models/cart_line.dart';
import '../../models/customer.dart';
import '../../models/item.dart';
import '../../models/item_unit.dart';
import '../../models/ledger_kind.dart';
import '../../models/payment_method.dart';
import '../../models/price_tier.dart';
import '../../models/sale.dart';
import '../../models/sale_kind.dart';
import '../../models/sale_summary.dart';
import '../../models/serial_record.dart';
import '../../models/serial_sold_exception.dart';
import '../../models/stock_reason.dart';
import '../../models/tender.dart';
import '../queries/sales_queries.dart';
import '../sources/database_schema.dart';
import '../sources/sqflite_source.dart';
import 'batch_writes.dart';
import 'consignment_writes.dart';
import 'customers_repository.dart';
import 'ledger_writes.dart';

class SalesRepository {
  static const int returnedWarrantyMonths = -1;

  final SqfliteSource _source;

  SalesRepository(this._source);

  String newId() => LedgerWrites.newId();

  Future<void> record(Sale sale) async {
    final Database db = await _source.open();
    await db.transaction((Transaction txn) => _write(txn, sale));
  }

  Future<void> recordExchange({required Sale returnSale, required Sale sale}) async {
    final Database db = await _source.open();
    await db.transaction((Transaction txn) async {
      await _write(txn, returnSale);
      await _write(txn, sale);
    });
  }

  Future<List<SaleSummary>> readHistory() async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(SalesQueries.history);
    return rows
        .map(
          (Map<String, Object?> row) => SaleSummary(
            totalCents: row[DatabaseSchema.columnTotalCents] as int? ?? 0,
            customerName: row[DatabaseSchema.columnCustomerName] as String? ?? '',
            id: row[DatabaseSchema.columnId] as String,
            number: row[DatabaseSchema.columnNumber] as String? ?? '',
            searchText: row['search_text'] as String? ?? '',
            createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
            kind: SaleKind.fromName(row[DatabaseSchema.columnKind] as String? ?? ''),
          ),
        )
        .toList();
  }

  Future<Sale?> readSale(String id) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> sales = await db.query(DatabaseSchema.tableSales, where: '${DatabaseSchema.columnId} = ?', whereArgs: <Object>[id]);
    if (sales.isEmpty) return null;
    final Map<String, Object?> row = sales.first;
    final List<Map<String, Object?>> lines = await db.rawQuery(SalesQueries.lines, <Object>[id]);
    final List<Map<String, Object?>> serials = await db.query(DatabaseSchema.tableSerials, orderBy: '${DatabaseSchema.columnCreatedAt}, rowid', where: '${DatabaseSchema.columnSaleId} = ?', whereArgs: <Object>[id]);
    final List<Map<String, Object?>> payments = await db.query(DatabaseSchema.tablePayments, where: '${DatabaseSchema.columnSaleId} = ?', whereArgs: <Object>[id]);
    final String? customerId = row[DatabaseSchema.columnCustomerId] as String?;
    final List<Map<String, Object?>> customers = customerId == null ? <Map<String, Object?>>[] : await db.query(DatabaseSchema.tableCustomers, where: '${DatabaseSchema.columnId} = ?', whereArgs: <Object>[customerId]);
    final int changeCents = row[DatabaseSchema.columnChangeCents] as int? ?? 0;
    return Sale(
      discountCents: row[DatabaseSchema.columnDiscountCents] as int? ?? 0,
      subtotalCents: row[DatabaseSchema.columnSubtotalCents] as int? ?? 0,
      totalCents: row[DatabaseSchema.columnTotalCents] as int? ?? 0,
      vatCents: row[DatabaseSchema.columnVatCents] as int? ?? 0,
      id: id,
      note: row[DatabaseSchema.columnNote] as String? ?? '',
      number: row[DatabaseSchema.columnNumber] as String? ?? '',
      staffName: row[DatabaseSchema.columnStaffName] as String? ?? '',
      originalSaleId: row[DatabaseSchema.columnOriginalSaleId] as String?,
      lines: _withSerials(lines.map(_toLine).toList(), serials),
      tenders: _toTenders(payments, changeCents),
      customer: customers.isEmpty ? null : CustomersRepository.toCustomer(customers.first),
      createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
      tier: PriceTier.fromName(row[DatabaseSchema.columnTier] as String? ?? ''),
      kind: SaleKind.fromName(row[DatabaseSchema.columnKind] as String? ?? ''),
    );
  }

  Future<Map<String, int>> returnedQuantities(String saleId) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(SalesQueries.returned, <Object>[saleId]);
    return <String, int>{
      for (final Map<String, Object?> row in rows)
        returnKey(row[DatabaseSchema.columnItemId] as String?, row[DatabaseSchema.columnDescription] as String? ?? '', row[DatabaseSchema.columnUnitName] as String? ?? ''): row['returned'] as int? ?? 0,
    };
  }

  Future<Set<String>> returnedSerials(String saleId) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(SalesQueries.returnedSerials, <Object>[saleId]);
    return <String>{for (final Map<String, Object?> row in rows) row[DatabaseSchema.columnSerial] as String? ?? ''};
  }

  Future<int> refundedCents(String saleId) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(SalesQueries.refunded, <Object>[saleId]);
    return rows.first['total'] as int? ?? 0;
  }

  Future<int> refundedCreditCents(String saleId) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(SalesQueries.refundedCredit, <Object>[saleId, PaymentMethod.credit.name]);
    return rows.first['total'] as int? ?? 0;
  }

  Future<bool> isNumberTaken(String number) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tableSales, columns: <String>[DatabaseSchema.columnId], limit: 1, where: '${DatabaseSchema.columnNumber} = ?', whereArgs: <Object>[number]);
    return rows.isNotEmpty;
  }

  Future<SerialSoldException?> soldSerial(List<String> serials) async {
    final Database db = await _source.open();
    for (final String serial in serials) {
      final SerialSoldException? sold = await _soldSerial(db, serial);
      if (sold != null) return sold;
    }
    return null;
  }

  Future<List<SerialRecord>> findSerial(String serial) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(SalesQueries.serialHistory, <Object>[serial.trim().toUpperCase()]);
    final List<SerialRecord> records = <SerialRecord>[];
    for (final Map<String, Object?> row in rows) {
      final int warranty = row[DatabaseSchema.columnWarrantyMonths] as int? ?? 0;
      if (warranty < 0) {
        if (records.isNotEmpty) records.last = _returned(records.last);
        continue;
      }
      records.add(
        SerialRecord(
          isReturned: false,
          warrantyMonths: warranty,
          customerName: row['customer_name'] as String? ?? '',
          itemName: row['item_name'] as String? ?? '',
          saleId: row[DatabaseSchema.columnSaleId] as String? ?? '',
          saleNumber: row['sale_number'] as String? ?? '',
          serial: row[DatabaseSchema.columnSerial] as String? ?? '',
          soldAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
        ),
      );
    }
    return records.reversed.toList();
  }

  static String returnKey(String? itemId, String description, String unitName) => '${itemId ?? description}|$unitName';

  Future<void> _write(Transaction txn, Sale sale) async {
    final int createdAt = sale.createdAt.millisecondsSinceEpoch;
    final int direction = sale.isReturn ? -1 : 1;
    final Customer? customer = sale.customer;
    await txn.insert(DatabaseSchema.tableSales, _saleRow(sale, createdAt));
    for (int index = 0; index < sale.lines.length; index++) {
      final CartLine line = sale.lines[index];
      final Item? item = line.item;
      await txn.insert(DatabaseSchema.tableSaleLines, _lineRow(sale.id, index, line));
      if (item == null) continue;
      await txn.insert(DatabaseSchema.tableStockMovements, _stockRow(line, createdAt, sale.isReturn));
      if (!sale.isReturn) await BatchWrites.consume(txn, itemId: item.id, qtyMilli: line.baseQtyMilli);
      if (!sale.isReturn) await ConsignmentWrites.consume(txn, createdAt: createdAt, qtyMilli: line.baseQtyMilli, itemId: item.id, saleNumber: sale.number);
      if (sale.isReturn) await _restoreStock(txn, sale, line, item.id, createdAt);
      await _writeSerials(txn, sale, line, item.id, createdAt);
    }
    for (final (int index, Tender tender) in sale.tenders.indexed) {
      final int applied = sale.appliedCentsAt(index);
      if (applied == 0) continue;
      await LedgerWrites.payment(txn, amountCents: applied * direction, createdAt: createdAt, customerId: customer?.id, saleId: sale.id, tender: tender);
      if (!sale.isReturn) await LedgerWrites.chequeIfAny(txn, createdAt: createdAt, customerId: customer?.id, customerName: sale.customerName, saleId: sale.id, tender: tender);
      if (customer != null && tender.method == PaymentMethod.credit) {
        await LedgerWrites.entry(txn, amountCents: applied * direction, createdAt: createdAt, customerId: customer.id, kind: sale.isReturn ? LedgerKind.saleReturn : LedgerKind.creditSale, note: sale.number, saleId: sale.id);
      }
    }
  }

  Future<void> _restoreStock(Transaction txn, Sale sale, CartLine line, String itemId, int createdAt) async {
    await BatchWrites.restore(txn, itemId: itemId, qtyMilli: line.baseQtyMilli);
    final String? originalSaleId = sale.originalSaleId;
    if (originalSaleId == null) return;
    final List<Map<String, Object?>> rows = await txn.rawQuery(SalesQueries.restore, <Object>[originalSaleId, originalSaleId, itemId]);
    final int? consumedAt = rows.first['consumed_at'] as int?;
    if (consumedAt == null) return;
    final int skipMilli = max(0, (rows.first['returned'] as int? ?? 0) - line.baseQtyMilli);
    await ConsignmentWrites.restore(txn, consumedAt: consumedAt, createdAt: createdAt, qtyMilli: line.baseQtyMilli, skipMilli: skipMilli, itemId: itemId, saleNumber: sale.number);
  }

  Future<void> _writeSerials(Transaction txn, Sale sale, CartLine line, String itemId, int createdAt) async {
    for (final String raw in line.serials) {
      final String serial = raw.trim().toUpperCase();
      if (serial.isEmpty) continue;
      if (!sale.isReturn) {
        final SerialSoldException? sold = await _soldSerial(txn, serial);
        if (sold != null) throw sold;
      }
      await txn.insert(DatabaseSchema.tableSerials, <String, Object?>{
        DatabaseSchema.columnCreatedAt: createdAt,
        DatabaseSchema.columnId: LedgerWrites.newId(),
        DatabaseSchema.columnItemId: itemId,
        DatabaseSchema.columnSaleId: sale.id,
        DatabaseSchema.columnSerial: serial,
        DatabaseSchema.columnWarrantyMonths: sale.isReturn ? returnedWarrantyMonths : max(0, line.warrantyMonths),
      });
    }
  }

  Future<SerialSoldException?> _soldSerial(DatabaseExecutor executor, String serial) async {
    final List<Map<String, Object?>> rows = await executor.rawQuery(SalesQueries.latestSerial, <Object>[serial.trim().toUpperCase()]);
    if (rows.isEmpty || (rows.first['warranty'] as int? ?? 0) < 0) return null;
    return SerialSoldException(saleNumber: rows.first['sale_number'] as String? ?? '', serial: serial.trim().toUpperCase());
  }

  Map<String, Object?> _saleRow(Sale sale, int createdAt) => <String, Object?>{
    DatabaseSchema.columnChangeCents: sale.changeCents,
    DatabaseSchema.columnCreatedAt: createdAt,
    DatabaseSchema.columnCustomerId: sale.customer?.id,
    DatabaseSchema.columnCustomerName: sale.customerName,
    DatabaseSchema.columnDiscountCents: sale.discountCents,
    DatabaseSchema.columnId: sale.id,
    DatabaseSchema.columnKind: sale.kind.name,
    DatabaseSchema.columnNote: sale.note,
    DatabaseSchema.columnNumber: sale.number,
    DatabaseSchema.columnOriginalSaleId: sale.originalSaleId,
    DatabaseSchema.columnStaffName: sale.staffName,
    DatabaseSchema.columnSubtotalCents: sale.subtotalCents,
    DatabaseSchema.columnTenderedCents: sale.tenderedCents,
    DatabaseSchema.columnTier: sale.tier.name,
    DatabaseSchema.columnTotalCents: sale.totalCents,
    DatabaseSchema.columnVatCents: sale.vatCents,
  };

  Map<String, Object?> _lineRow(String saleId, int lineNo, CartLine line) => <String, Object?>{
    DatabaseSchema.columnAmountCents: line.amountCents,
    DatabaseSchema.columnCostCents: line.unit.costCents,
    DatabaseSchema.columnDescription: line.description,
    DatabaseSchema.columnFactor: line.unit.factor,
    DatabaseSchema.columnId: LedgerWrites.newId(),
    DatabaseSchema.columnItemId: line.item?.id,
    DatabaseSchema.columnLineNo: lineNo,
    DatabaseSchema.columnNote: line.note,
    DatabaseSchema.columnQtyMilli: line.qtyMilli,
    DatabaseSchema.columnSaleId: saleId,
    DatabaseSchema.columnUnitName: line.unit.name,
    DatabaseSchema.columnUnitPriceCents: line.unitPriceCents,
  };

  Map<String, Object?> _stockRow(CartLine line, int createdAt, bool isReturn) => <String, Object?>{
    DatabaseSchema.columnCreatedAt: createdAt,
    DatabaseSchema.columnId: LedgerWrites.newId(),
    DatabaseSchema.columnItemId: line.item!.id,
    DatabaseSchema.columnQtyMilli: isReturn ? line.baseQtyMilli : -line.baseQtyMilli,
    DatabaseSchema.columnReason: isReturn ? StockReason.saleReturn.name : StockReason.sale.name,
  };

  CartLine _toLine(Map<String, Object?> row) {
    final String? itemId = row[DatabaseSchema.columnItemId] as String?;
    final String unitName = row[DatabaseSchema.columnUnitName] as String? ?? '';
    final int unitPriceCents = row[DatabaseSchema.columnUnitPriceCents] as int? ?? 0;
    final Item? item = itemId == null || row['item_units'] == null
        ? null
        : Item(
            isDecimal: row['item_decimal'] == 1,
            isVatExempt: row['item_vat_exempt'] == 1,
            code: row['item_code'] as String? ?? '',
            id: itemId,
            name: row['item_name'] as String? ?? '',
            units: (jsonDecode(row['item_units'] as String) as List<dynamic>).map((dynamic e) => ItemUnit.fromJson(e as Map<String, dynamic>)).toList(),
          );
    final ItemUnit unit =
        item?.units.where((ItemUnit candidate) => candidate.name == unitName).firstOrNull ??
        ItemUnit(factor: row[DatabaseSchema.columnFactor] as int? ?? 1, minCents: 0, retailCents: unitPriceCents, wholesaleCents: unitPriceCents, name: unitName);
    return CartLine(
      isPriceOverridden: false,
      qtyMilli: row[DatabaseSchema.columnQtyMilli] as int? ?? 0,
      unitPriceCents: unitPriceCents,
      description: row[DatabaseSchema.columnDescription] as String? ?? '',
      note: row[DatabaseSchema.columnNote] as String? ?? '',
      item: item,
      unit: unit,
    );
  }

  List<CartLine> _withSerials(List<CartLine> lines, List<Map<String, Object?>> rows) {
    if (rows.isEmpty) return lines;
    final Map<String, List<Map<String, Object?>>> byItem = <String, List<Map<String, Object?>>>{};
    for (final Map<String, Object?> row in rows) {
      byItem.putIfAbsent(row[DatabaseSchema.columnItemId] as String? ?? '', () => <Map<String, Object?>>[]).add(row);
    }
    return <CartLine>[
      for (final CartLine line in lines)
        if (line.item == null || !byItem.containsKey(line.item!.id)) line else _takeSerials(line, byItem[line.item!.id]!),
    ];
  }

  CartLine _takeSerials(CartLine line, List<Map<String, Object?>> pool) {
    final int units = max(1, line.baseQtyMilli ~/ milliPerUnit);
    final List<Map<String, Object?>> taken = pool.take(units).toList();
    pool.removeRange(0, taken.length);
    if (taken.isEmpty) return line;
    return line.copyWith(warrantyMonths: max(0, taken.first[DatabaseSchema.columnWarrantyMonths] as int? ?? 0), serials: <String>[for (final Map<String, Object?> row in taken) row[DatabaseSchema.columnSerial] as String? ?? '']);
  }

  List<Tender> _toTenders(List<Map<String, Object?>> rows, int changeCents) {
    final List<Tender> tenders = <Tender>[
      for (final Map<String, Object?> row in rows)
        Tender(amountCents: (row[DatabaseSchema.columnAmountCents] as int? ?? 0).abs(), reference: row[DatabaseSchema.columnReference] as String? ?? '', method: PaymentMethod.fromName(row[DatabaseSchema.columnMethod] as String? ?? '')),
    ];
    final int lastCash = tenders.lastIndexWhere((Tender tender) => tender.method.isCash);
    if (lastCash >= 0) tenders[lastCash] = tenders[lastCash].withAmount(tenders[lastCash].amountCents + changeCents);
    return tenders;
  }

  SerialRecord _returned(SerialRecord record) =>
      SerialRecord(isReturned: true, warrantyMonths: record.warrantyMonths, customerName: record.customerName, itemName: record.itemName, saleId: record.saleId, saleNumber: record.saleNumber, serial: record.serial, soldAt: record.soldAt);
}
