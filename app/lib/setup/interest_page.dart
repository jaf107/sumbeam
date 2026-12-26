import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../settings/interest_choice.dart';
import '../settings/settings.dart';
import '../shared/big_button.dart';
import '../shared/link_button.dart';
import 'setup_page.dart';

/// Asks what should happen to interest. The answer can say something about a person's faith, so they must agree first.
class InterestPage extends StatefulWidget {
  const InterestPage({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<InterestPage> createState() => _InterestPageState();
}

class _InterestPageState extends State<InterestPage> {
  InterestIs? _chosen;

  void _save() {
    final store = MoneyScope.read(context);
    final settings = store.now.settings.copyWith(interestIs: _chosen);
    store.change(store.now.copyWith(settings: settings));
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) => SetupPage(
    part: 3,
    title: 'Halal or Regular?',
    text: 'It only changes how interest is treated.',
    buttons: [
      BigButton(
        _chosen == null ? 'Choose one to continue' : 'Agree and continue',
        onTap: _chosen == null ? null : _save,
      ),
      LinkButton('Decide later', onTap: widget.onDone),
    ],
    children: [
      InterestChoice(chosen: _chosen, onChoose: (choice) => setState(() => _chosen = choice)),
      Paragraph(
        'Your answer can say something about your faith, so we use it for this and nothing else. You can change it '
        'any time.',
        color: Look.of(context).quietInk,
      ),
    ],
  );
}
