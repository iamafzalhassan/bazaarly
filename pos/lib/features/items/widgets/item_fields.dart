import 'package:flutter/widgets.dart';

import '../../../core/extensions/number_formatting.dart';
import '../../../models/item.dart';
import '../../../models/item_unit.dart';

class UnitFields {
  final TextEditingController costController;
  final TextEditingController factorController;
  final TextEditingController minController;
  final TextEditingController nameController;
  final TextEditingController retailController;
  final TextEditingController wholesaleController;

  UnitFields(ItemUnit? unit)
    : costController = TextEditingController(text: _price(unit?.costCents)),
      factorController = TextEditingController(text: unit == null || unit.factor <= 1 ? '' : '${unit.factor}'),
      minController = TextEditingController(text: _price(unit?.minCents)),
      nameController = TextEditingController(text: unit?.name ?? ''),
      retailController = TextEditingController(text: _price(unit?.retailCents)),
      wholesaleController = TextEditingController(text: _price(unit?.wholesaleCents));

  int get costCents => costController.text.asCentsOrNull ?? 0;
  int get factor => int.tryParse(factorController.text.replaceAll(',', '').trim()) ?? 0;
  int get minCents => minController.text.asCentsOrNull ?? 0;
  int get retailCents => retailController.text.asCentsOrNull ?? 0;
  int get wholesaleCents => wholesaleController.text.trim().isEmpty ? retailCents : wholesaleController.text.asCentsOrNull ?? 0;

  String get name => nameController.text.trim().toUpperCase();

  void dispose() {
    for (final TextEditingController controller in <TextEditingController>[costController, factorController, minController, nameController, retailController, wholesaleController]) {
      controller.dispose();
    }
  }

  ItemUnit toUnit({required bool isBase}) => ItemUnit(costCents: costCents, factor: isBase ? 1 : factor, minCents: minCents, retailCents: retailCents, wholesaleCents: wholesaleCents, name: name);

  static String _price(int? cents) => cents == null || cents <= 0 ? '' : cents.asAmount;
}

class ItemFields {
  final List<UnitFields> units;

  final TextEditingController codeController;
  final TextEditingController nameController;
  final TextEditingController openingController;
  final TextEditingController reorderController;

  bool isArchived;
  bool isDecimal;
  bool isVatExempt;
  bool tracksSerials;

  String groupId;

  ItemFields(Item? item)
    : units = item == null ? <UnitFields>[UnitFields(null)] : item.units.map(UnitFields.new).toList(),
      codeController = TextEditingController(text: item?.code ?? ''),
      nameController = TextEditingController(text: item?.name ?? ''),
      openingController = TextEditingController(),
      reorderController = TextEditingController(text: (item?.reorderMilli ?? 0) > 0 ? item!.reorderMilli.asQuantity : ''),
      isArchived = item?.isArchived ?? false,
      isDecimal = item?.isDecimal ?? false,
      isVatExempt = item?.isVatExempt ?? false,
      tracksSerials = item?.tracksSerials ?? false,
      groupId = item?.groupId ?? '';

  int get openingStockMilli => openingController.text.asMilliOrNull ?? 0;
  int get reorderMilli => reorderController.text.asMilliOrNull ?? 0;

  String get baseUnitName => units.first.name.isEmpty ? 'BASE UNITS' : units.first.name;

  String? get problem {
    if (nameController.text.trim().isEmpty) return 'Give the item a name';
    final Set<String> names = <String>{};
    for (int index = 0; index < units.length; index++) {
      final UnitFields unit = units[index];
      if (unit.name.isEmpty) return 'Every unit needs a name, like PCS, DOZEN or KG';
      if (!names.add(unit.name)) return 'Two units are both called ${unit.name}';
      if (index > 0 && unit.factor < 2) return '${unit.name} must hold at least 2 $baseUnitName';
      if (unit.retailCents <= 0) return '${unit.name} needs a retail price';
      if (unit.wholesaleCents > unit.retailCents) return '${unit.name} wholesale price is higher than retail';
      if (unit.minCents > unit.wholesaleCents) return '${unit.name} minimum price is higher than wholesale';
    }
    return null;
  }

  void addUnit() => units.add(UnitFields(null));

  void dispose() {
    for (final UnitFields unit in units) {
      unit.dispose();
    }
    for (final TextEditingController controller in <TextEditingController>[codeController, nameController, openingController, reorderController]) {
      controller.dispose();
    }
  }

  void removeUnit(UnitFields unit) => units.remove(unit);

  void syncSaved(Item previous, Item current) {
    isArchived = current.isArchived;
    groupId = current.groupId;
    if (previous.code != current.code) codeController.text = current.code;
    for (final UnitFields unit in units) {
      final ItemUnit? before = previous.units.where((ItemUnit saved) => saved.name == unit.name).firstOrNull;
      final ItemUnit? after = current.units.where((ItemUnit saved) => saved.name == unit.name).firstOrNull;
      if (before != null && after != null && before.costCents != after.costCents) unit.costController.text = UnitFields._price(after.costCents);
    }
  }

  Item toItem(String id) => Item(
    isArchived: isArchived,
    isDecimal: isDecimal,
    isVatExempt: isVatExempt,
    tracksSerials: tracksSerials && !isDecimal,
    reorderMilli: reorderMilli,
    code: codeController.text.trim().toUpperCase(),
    groupId: groupId,
    id: id,
    name: nameController.text.trim().toUpperCase(),
    units: <ItemUnit>[for (int index = 0; index < units.length; index++) units[index].toUnit(isBase: index == 0)],
  );
}
