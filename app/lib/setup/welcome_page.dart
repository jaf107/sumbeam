import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../shared/big_button.dart';
import '../shared/link_button.dart';
import 'setup_page.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key, required this.onStart, required this.onSignIn});

  final VoidCallback onStart;
  final VoidCallback onSignIn;

  /// Only a picture: how tall each bar is, from 0 to 1.
  static const _bars = [
    .24, .32, .1, .28, .5, .18, .3, .16, .4, .58, .22, .3, .62, .26, .2, //
    .48, .14, .66, .36, .22, .44, .54, .3, .72, .34, .9, .46, 1.0,
  ];

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return SetupPage(
      picture: ExcludeSemantics(
        child: SizedBox(
          height: 150,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 3,
            children: [
              for (final height in _bars)
                Expanded(
                  child: FractionallySizedBox(
                    heightFactor: height,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        // Taller bars are stronger, as on Home.
                        color: look.spending[4 - (height * 4).floor()].color,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      title: 'Sumbeam',
      buttons: [
        BigButton('Get started', onTap: onStart),
        LinkButton('I’ve used Sumbeam before', onTap: onSignIn),
      ],
      children: [
        Text('See where your money goes without writing it down.', style: wordsStyle(context, WordSize.heading)),
        Paragraph(
          'Sumbeam reads the alerts your bank and bKash already send. It can never move your money.',
          color: look.quietInk,
        ),
      ],
    );
  }
}
