import 'package:flutter/widgets.dart';

import '../../models/shop_profile.dart';
import '../../models/trade_pack.dart';
import '../utils/invoice_number_generator.dart';

class ShopFields {
  final FocusNode buildingFocus = FocusNode();
  final FocusNode cityFocus = FocusNode();
  final FocusNode deviceIdFocus = FocusNode();
  final FocusNode nameFocus = FocusNode();
  final FocusNode numberFocus = FocusNode();
  final FocusNode phone1Focus = FocusNode();
  final FocusNode phone2Focus = FocusNode();
  final FocusNode phone3Focus = FocusNode();
  final FocusNode prefixFocus = FocusNode();
  final FocusNode streetFocus = FocusNode();

  final TextEditingController buildingController;
  final TextEditingController cityController;
  final TextEditingController deviceIdController;
  final TextEditingController nameController;
  final TextEditingController numberController;
  final TextEditingController phone1Controller;
  final TextEditingController phone2Controller;
  final TextEditingController phone3Controller;
  final TextEditingController prefixController;
  final TextEditingController streetController;

  ShopFields(ShopProfile profile)
    : buildingController = TextEditingController(text: profile.addressBuilding),
      cityController = TextEditingController(text: profile.addressCity),
      deviceIdController = TextEditingController(text: profile.deviceId),
      nameController = TextEditingController(text: profile.name),
      numberController = TextEditingController(text: profile.addressNo),
      phone1Controller = TextEditingController(text: profile.printablePhones.elementAtOrNull(0)),
      phone2Controller = TextEditingController(text: profile.printablePhones.elementAtOrNull(1)),
      phone3Controller = TextEditingController(text: profile.printablePhones.elementAtOrNull(2)),
      prefixController = TextEditingController(text: profile.invoicePrefix),
      streetController = TextEditingController(text: profile.addressStreet);

  List<String> get phones => <String>[for (final TextEditingController controller in phoneControllers) controller.text.trim()].where((String phone) => phone.isNotEmpty).toList();

  List<TextEditingController> get phoneControllers => <TextEditingController>[phone1Controller, phone2Controller, phone3Controller];

  String invoiceNumber(int sequence) => InvoiceNumberGenerator.build(sequence: sequence, deviceId: deviceIdController.text.trim().toUpperCase(), prefix: prefixController.text.trim().toUpperCase());

  ShopProfile toProfile({required List<TradePack> tradePacks}) => ShopProfile(
    addressBuilding: buildingController.text.trim(),
    addressCity: cityController.text.trim(),
    addressNo: numberController.text.trim(),
    addressStreet: streetController.text.trim(),
    deviceId: deviceIdController.text.trim().toUpperCase(),
    invoicePrefix: prefixController.text.trim().toUpperCase(),
    name: nameController.text.trim(),
    phones: phones,
    tradePacks: tradePacks,
  );

  void dispose() {
    for (final ChangeNotifier notifier in <ChangeNotifier>[
      buildingFocus,
      cityFocus,
      deviceIdFocus,
      nameFocus,
      numberFocus,
      phone1Focus,
      phone2Focus,
      phone3Focus,
      prefixFocus,
      streetFocus,
      buildingController,
      cityController,
      deviceIdController,
      nameController,
      numberController,
      phone1Controller,
      phone2Controller,
      phone3Controller,
      prefixController,
      streetController,
    ]) {
      notifier.dispose();
    }
  }
}
