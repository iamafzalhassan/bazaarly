import 'package:flutter/painting.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../models/catalogue_entry.dart';

extension StockStyle on CatalogueEntry {
  TextStyle get stockStyle {
    if (isOut) return AppTextStyles.errorHint;
    if (isLow) return AppTextStyles.listSecondary.copyWith(color: AppColors.warning);
    return AppTextStyles.listSecondary;
  }
}
