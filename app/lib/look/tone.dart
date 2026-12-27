import 'dart:ui';

import 'look.dart';

/// Which total something changes. A colour never says this alone: there is always an icon and a word with it.
enum Tone {
  /// Money that is gone.
  spending,

  /// Money that is new.
  income,

  /// Money that only moved, or that comes off the spending.
  moved,

  /// Changes no total.
  nothing;

  /// Behind an icon or a button.
  Fill soft(Look look) => switch (this) {
    spending => look.softSpending,
    income => look.softIncome,
    moved => look.softMoved,
    nothing => Fill(look.tint, look.ink),
  };

  /// The round spot in the middle of a large button.
  Fill strong(Look look) => switch (this) {
    spending => look.spending.first,
    income => look.income.first,
    moved => look.moved,
    nothing => Fill(look.quietInk, look.page),
  };

  /// For an amount on a card or on the page.
  Color text(Look look) => switch (this) {
    spending => look.spendingText,
    income => look.incomeText,
    moved => look.movedText,
    nothing => look.ink,
  };
}
