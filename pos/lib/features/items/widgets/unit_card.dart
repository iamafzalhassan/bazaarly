import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_text_field.dart';
import 'item_fields.dart';

class UnitCard extends StatelessWidget {
  const UnitCard({super.key, required this.baseUnitName, required this.label, required this.fields, required this.onChanged, this.onRemove});

  final String baseUnitName;
  final String label;

  final UnitFields fields;

  final ValueChanged<String> onChanged;

  final VoidCallback? onRemove;

  bool get _isBase => onRemove == null;

  Widget _header() => SizedBox(
    height: AppSpacing.iconButtonSize,
    child: Row(
      children: <Widget>[
        Expanded(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
        ),
        if (!_isBase)
          IconButton(
            icon: const Icon(Icons.close, size: AppSpacing.iconButton),
            onPressed: onRemove,
            tooltip: 'Remove $label',
          ),
      ],
    ),
  );

  Widget _nameField() => AppTextField(
    controller: fields.nameController,
    inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
    label: _isBase ? 'Unit Name, like PCS or KG' : 'Pack Name, like DOZEN or CARTON',
    onChanged: onChanged,
    textCapitalization: TextCapitalization.characters,
    textInputAction: TextInputAction.next,
  );

  Widget _factorField() => AppTextField(
    controller: fields.factorController,
    inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
    keyboardType: TextInputType.number,
    label: 'Holds How Many $baseUnitName',
    onChanged: onChanged,
    selectAllOnFocus: true,
    textInputAction: TextInputAction.next,
  );

  Widget _priceField(TextEditingController controller, String label) => AppTextField(
    controller: controller,
    inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    label: label,
    onChanged: onChanged,
    prefixText: 'Rs. ',
    selectAllOnFocus: true,
    textInputAction: TextInputAction.next,
  );

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.divider),
      borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      color: AppColors.surfaceCard,
    ),
    padding: const EdgeInsets.fromLTRB(AppSpacing.cardPadding, AppSpacing.xs, AppSpacing.xs, AppSpacing.cardPadding),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _header(),
        const SizedBox(height: AppSpacing.xs),
        Padding(
          padding: const EdgeInsets.only(right: AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(flex: 2, child: _nameField()),
                  if (!_isBase) const SizedBox(width: AppSpacing.md),
                  if (!_isBase) Expanded(child: _factorField()),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: _priceField(fields.costController, 'Cost (Optional)')),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Expanded(child: _priceField(fields.retailController, 'Retail Price')),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: _priceField(fields.wholesaleController, 'Wholesale (Optional)')),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: _priceField(fields.minController, 'Lowest Price (Optional)')),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
