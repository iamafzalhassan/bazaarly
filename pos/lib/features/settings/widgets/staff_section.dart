import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/tap_card.dart';
import '../../../models/staff_member.dart';

class StaffSection extends StatelessWidget {
  const StaffSection({super.key, required this.staff, required this.onEdit, required this.onAdd});

  final List<StaffMember> staff;

  final ValueChanged<StaffMember> onEdit;

  final VoidCallback onAdd;

  Widget _tile(StaffMember member) => TapCard(
    onTap: () => onEdit(member),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(member.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(member.role.label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        Text(
          member.isActive ? 'CAN SIGN IN' : 'BLOCKED',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.overline.copyWith(color: member.isActive ? AppColors.success : AppColors.danger),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      const SectionHeader(label: 'STAFF'),
      Text(
        staff.isEmpty ? 'No staff yet, so the counter is open to anyone. Add staff to make each person sign in with their own PIN.' : 'Everyone signs in at the counter with their PIN. Sales and changes are recorded under their name.',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.listSecondary,
      ),
      const SizedBox(height: AppSpacing.md),
      for (final StaffMember member in staff) ...<Widget>[_tile(member), const SizedBox(height: AppSpacing.sm)],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: const Icon(Icons.person_add_alt, size: AppSpacing.iconButton),
          label: const Text('Add Staff', maxLines: 1, overflow: TextOverflow.ellipsis),
          onPressed: onAdd,
        ),
      ),
    ],
  );
}
