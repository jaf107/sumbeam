import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/account.dart';
import '../money/card_fee.dart';
import '../money/days.dart';
import '../money/fee_year.dart';
import '../money/money_store.dart';
import '../shared/ask_amount.dart';
import '../shared/choice_sheet.dart';
import '../shared/open_page.dart';

/// Asks how the fee is waived. For a new rule it goes on to the target, the month and the count so far.
/// [context] is a page that stays open, because one question follows another.
void askHowWaived(BuildContext context, Account card) {
  final store = MoneyScope.read(context);
  final old = store.now.feeYearOf(card)?.fee;
  showQuestion(
    context,
    title: 'How is the fee waived?',
    text: 'Your own deal, or the rule your bank gives.',
    answers: [
      for (final by in FeeCount.values) (by.name, () => _askNewTarget(context, card, by)),
      ('I don’t pay a fee', () => store.change(store.now.withFee(card.name, CardFee(fee: old?.fee)), notice: 'Saved')),
    ],
  );
}

void _askNewTarget(BuildContext context, Account card, FeeCount by) {
  final store = MoneyScope.read(context);
  final old = store.now.feeYearOf(card)?.fee;
  // The same kind again only changes the number.
  if (old?.target?.by == by) return askNeeded(context, card);
  _askNeeded(
    context,
    by,
    onSave: (needed) {
      final target = FeeTarget(by, needed);
      // The fee, the date and the answer about asking belong to the card, so they stay.
      final fee = old == null || old.hasNoFee
          ? CardFee(target: target, isUnsure: true, fee: old?.fee)
          : old.copyWith(target: target, isUnsure: true, isWaived: false, isRedeemed: false);
      store.change(store.now.withFee(card.name, fee));
      if (!context.mounted) return;
      void askCount() => askHave(context, _now(context, card));
      store.now.feeYearOf(_now(context, card))?.fee.endsOn == null
          ? askFeeMonth(context, card, then: askCount)
          : askCount();
    },
  );
}

/// The card as it is now, since each answer changes it.
Account _now(BuildContext context, Account card) => MoneyScope.read(context).now.accountCalled(card.name)!;

/// Changes the number that is needed.
void askNeeded(BuildContext context, Account card) {
  final store = MoneyScope.read(context);
  final fee = store.now.feeYearOf(card)!.fee;
  final target = fee.target!;
  _askNeeded(
    context,
    target.by,
    start: target.needed,
    onSave: (needed) => store.change(
      store.now.withFee(card.name, fee.copyWith(target: target.withNeeded(needed))),
      notice: 'Target changed',
    ),
  );
}

void _askNeeded(BuildContext context, FeeCount by, {int? start, required ValueChanged<int> onSave}) => openFullPage(
  context,
  AskAmount(
    title: switch (by) {
      FeeCount.purchases => 'Purchases needed in a year',
      FeeCount.spending => 'Spending needed in a year',
      FeeCount.points => 'Points needed in a year',
    },
    help: (_) => 'Your bank’s card page or helpline can tell you.',
    isMoney: by == FeeCount.spending,
    start: start,
    onSave: onSave,
  ),
);

/// How much the person has so far. Sumbeam counts on from there.
void askHave(BuildContext context, Account card, {bool isSecond = false}) {
  final store = MoneyScope.read(context);
  final year = store.now.feeYearOf(card)!;
  final target = isSecond ? year.fee.second! : year.fee.target!;
  final isKnown = target.by == FeeCount.points ? target.correction > 0 : !year.fee.isUnsure && !isSecond;
  openFullPage(
    context,
    AskAmount(
      title: switch (target.by) {
        FeeCount.purchases => 'Purchases so far this year',
        FeeCount.spending => 'Spent so far this year',
        FeeCount.points => 'Points you have now',
      },
      help: (_) => 'A rough number is fine. Your bank can tell you.',
      isMoney: target.by == FeeCount.spending,
      start: isKnown ? year.have(target) : null,
      mayBeZero: true,
      onUnsure: isSecond
          ? null
          : () => store.change(
              store.now.withFee(card.name, year.fee.copyWith(target: target.withCorrection(0), isUnsure: true)),
              notice: 'Counting from now on',
            ),
      onSave: (have) => store.change(
        store.now.withFeeCount(card, have, isSecond: isSecond),
        notice: isSecond ? 'Second way saved' : 'Count saved',
      ),
    ),
  );
}

/// The month the bank charges the fee. The card's year ends then.
void askFeeMonth(BuildContext context, Account card, {VoidCallback? then}) {
  final store = MoneyScope.read(context);
  final today = store.now.today;
  void save(DateTime? startsOn, String notice) {
    store.change(store.now.withFeeDate(_now(context, card), startsOn), notice: notice);
    then?.call();
  }

  final end = store.now.feeYearOf(_now(context, card))?.fee.endsOn;
  showChoices(
    context,
    title: 'When is the fee charged?',
    text: 'Your card’s year ends then. An old bill shows it.',
    choices: [
      for (var month = 1; month <= 12; month++)
        SheetChoice(
          name: DateTime.utc(2000, month).monthName,
          icon: AppIcon.calendar,
          isChosen: end?.month == month,
          onTap: () => save(yearEndingIn(month, today: today), 'Date saved'),
        ),
      SheetChoice(name: 'Not sure', icon: AppIcon.help, onTap: () => save(null, 'No deadline for now')),
    ],
  );
}

/// What the bank takes when it isn't waived.
void askFee(BuildContext context, Account card) {
  final store = MoneyScope.read(context);
  final fee = store.now.feeYearOf(card)!.fee;
  openFullPage(
    context,
    AskAmount(
      title: 'The yearly fee',
      help: (_) => 'With VAT, as it shows on your bill.',
      start: fee.fee,
      onSave: (amount) => store.change(store.now.withFee(card.name, fee.copyWith(fee: amount)), notice: 'Fee saved'),
    ),
  );
}

/// Some banks give two ways, such as purchases or spending.
void askSecondWay(BuildContext context, Account card) {
  final store = MoneyScope.read(context);
  final fee = store.now.feeYearOf(card)!.fee;
  showQuestion(
    context,
    title: 'Add a second way',
    text: 'Reaching either one is enough.',
    answers: [
      for (final by in FeeCount.values)
        if (by != fee.target!.by)
          (
            by.name,
            () => _askNeeded(
              context,
              by,
              onSave: (needed) {
                store.change(store.now.withFee(card.name, fee.copyWith(second: (FeeTarget(by, needed),))));
                if (context.mounted) askHave(context, _now(context, card), isSecond: true);
              },
            ),
          ),
      if (fee.second != null)
        (
          'Remove the second way',
          () => store.change(store.now.withFee(card.name, fee.copyWith(second: (null,))), notice: 'Second way removed'),
        ),
    ],
  );
}
