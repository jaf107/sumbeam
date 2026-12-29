import 'account.dart';
import 'changes.dart';
import 'my_money.dart';
import 'question.dart';
import 'source.dart';

/// What a person does once, whenever they like. It is kept apart from the daily questions in the Inbox.
enum SetupTask { amounts, categories, sms, interest }

/// With this many shops or fewer left without a category, the Inbox asks about each one instead.
const fewShops = 5;

extension SetupLeft on MyMoney {
  /// Empty when everything is done. The line on Home and in the Inbox is then gone.
  List<SetupTask> get setupLeft => [
    if (accountsToCheck.isNotEmpty) SetupTask.amounts,
    if (unsortedShops.length > fewShops) SetupTask.categories,
    if (_asksAboutSms) SetupTask.sms,
    if (settings.interestIs == null) SetupTask.interest,
  ];

  /// Not once the person has said no to it.
  bool get _asksAboutSms {
    final sms = sources.where((s) => s.kind == SourceKind.sms).firstOrNull;
    return sms == null || sms.state == SourceState.notSetUp;
  }

  /// Accounts without an amount, and those that messages are about but nobody confirmed yet.
  List<AccountToCheck> get accountsToCheck => [
    for (final account in withoutAmount) AccountToCheck(account),
    for (final question in allOpenQuestions)
      if (question.foundAccount case final account?) AccountToCheck(account, question),
  ];

  MyMoney withChecked(AccountToCheck one, int amount) {
    final question = one.question;
    final added = question == null ? this : withAnswer(question.id, question.answers.first);
    return added.withAmount(one.account.name, amount);
  }

  MyMoney withNotMine(AccountToCheck one) {
    final question = one.question;
    return question == null
        ? withoutAccount(one.account.name, alsoItsEntries: true)
        : withAnswer(question.id, question.answers.last);
  }

  /// The new card is one the person has, with another number. Its sender writes about both.
  MyMoney withSameCard(AccountToCheck one, Answer answer) => withAnswer(one.question!.id, answer);

  /// Someone who just connected Gmail gets every account from their emails, and checks them later.
  MyMoney get withFoundAccounts {
    var next = this;
    for (final question in allOpenQuestions) {
      if (question.foundAccount != null) next = next.withAnswer(question.id, question.answers.first);
    }
    return next;
  }
}

/// An account whose amount is asked for. With a [question], it isn't in the person's accounts yet.
class AccountToCheck {
  const AccountToCheck(this.account, [this.question]);

  final Account account;
  final Question? question;
}
