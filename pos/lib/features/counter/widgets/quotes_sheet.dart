import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../core/widgets/tap_card.dart';
import '../../../models/quote.dart';
import '../../../models/quote_status.dart';
import '../controller/quotes_providers.dart';

class QuotesSheet extends ConsumerStatefulWidget {
  const QuotesSheet({super.key, required this.onPrint, required this.onReopen, required this.onShare});

  final ValueChanged<Quote> onPrint;
  final ValueChanged<Quote> onReopen;
  final ValueChanged<Quote> onShare;

  @override
  ConsumerState<QuotesSheet> createState() => _QuotesSheetState();
}

class _QuotesSheetState extends ConsumerState<QuotesSheet> {
  static final DateFormat _dateFormat = DateFormat('dd MMM yy');

  final TextEditingController _searchController = TextEditingController();

  void _refresh(String _) => setState(() {});

  void _reopen(Quote quote) {
    widget.onReopen(quote);
    Navigator.of(context).pop();
  }

  Widget _tile(Quote quote, DateTime now) {
    final QuoteStatus status = quote.statusAt(now);
    return TapCard(
      onTap: () => _reopen(quote),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(quote.label.isEmpty ? quote.number : '${quote.number}  ·  ${quote.label}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${status.label}  ·  ${quote.lines.length} LINES  ·  VALID UNTIL ${_dateFormat.format(quote.expiresAt).toUpperCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: status == QuoteStatus.expired ? AppTextStyles.errorHint : AppTextStyles.listSecondary,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: AppSpacing.amountColumn,
            child: Text(quote.totalCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
          ),
          IconButton(
            icon: const Icon(Icons.print_outlined, size: AppSpacing.iconButton),
            onPressed: () => widget.onPrint(quote),
            tooltip: 'Print quote',
          ),
          IconButton(
            icon: const Icon(Icons.chat_outlined, color: AppColors.success, size: AppSpacing.iconButton),
            onPressed: () => widget.onShare(quote),
            tooltip: 'Send on WhatsApp',
          ),
        ],
      ),
    );
  }

  Widget _list(List<Quote> quotes) {
    final DateTime now = DateTime.now();
    final List<Quote> visible = quotes.where((Quote quote) => quote.matches(_searchController.text)).toList();
    if (visible.isEmpty) {
      return EmptyState(icon: Icons.request_quote_outlined, message: quotes.isEmpty ? 'Save a quote from the bill to find it here later.' : 'Nothing matches that search.', title: quotes.isEmpty ? 'No quotes yet' : 'No matching quotes');
    }
    return ListView.separated(
      itemBuilder: (BuildContext context, int index) => _tile(visible[index], now),
      itemCount: visible.length,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Quotes',
      children: <Widget>[
        AppTextField(
          controller: _searchController,
          inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
          label: 'Search Quote, Customer or Item',
          onChanged: _refresh,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.search,
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: AppSpacing.pickerListHeight,
          child: ref
              .watch(quotesControllerProvider)
              .when(
                data: _list,
                error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'Quotes could not be read from this tablet.', title: 'Something went wrong'),
                loading: () => const Center(child: AppLoader()),
              ),
        ),
      ],
    ),
  );
}
