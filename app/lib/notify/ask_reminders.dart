import 'dart:async';

import 'package:flutter/widgets.dart';

import '../shared/choice_sheet.dart';
import 'keep_reminders.dart';

/// The first time only. The system's own question comes only after "Allow".
void askForReminders(BuildContext context, KeepReminders reminders) => showQuestion(
  context,
  title: 'Allow reminders?',
  text: 'Sumbeam can remind you of bills and late money.',
  firstIsMain: true,
  answers: [
    ('Allow', () => unawaited(reminders.answered(allow: true))),
    ('Not now', () => unawaited(reminders.answered(allow: false))),
  ],
);
