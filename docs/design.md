# Design

**The bigger and stronger the shade, the more money it was.** Green is money in or money you have. Red is money that went out or is owed. Those two rules cover every bar, tile and badge. In the Inbox, blue is money that only moved or comes off spending, and grey changes nothing.

The exact colours, sizes and fonts are in `app/lib/look/`. Run the app to see them: it opens with an invented December.

## Mahin's rules

- **Prototype first.** A new screen is drawn and shown to Mahin before anyone codes it.
- **Nothing jumps.** Changing a choice never moves the controls or the page. `app/test/nothing_moves_test.dart` checks this, so add new screens to it.
- **Every device size works**, upright and sideways. Add new pages to `app/test/every_device_test.dart`.
- **Setup is easy.** Every step has a way back that keeps the answers.
- **Little text.** Use icons, a few words and an example. A wall of text, a feature table or a list of labels was turned down each time.
- **Lists sit in cards**, each with its heading, and its total in a badge.
- **A choice is obvious.** The selected option is filled, or has a thick outline and a tick.
- **Home stays uncrowded.** One big number per section and at most one row of choices. The rest opens on a tap.
- **One coherent whole.** Liking a detail somewhere is a hint about a need, not a request to paste it in.

## How to follow them

- **Colours:** screens never name one. They use the names in `look.dart`, so all four themes (Sumbeam, Bold, Tide, Dusk) work, light and dark. A shade is only ever used for an amount. The one exception: a row that ends or removes something, such as Sign out, has its icon and name in the money-out colour (`ListRow(isDestructive: true)`), and the button that confirms it is filled with that colour (`BigButton(isDestructive: true)`, `showQuestion(destructive: ...)`).
- **Never colour alone:** money in also has a plus sign or words.
- **One signal:** the "needs you" colour always means that the person has something to do.
- **Text:** `words.dart` holds the only sizes, in two weights. What a person types into is at least 16 points, or iPhones zoom the page in.
- **Touch:** every control is at least 44 points tall, even when it looks smaller.
- **Undo:** every change to money can be undone.
- **Browsers:** never name one in the app. People use Chrome on an iPhone too.

## Words and numbers

- Write amounts as ৳1,860, without .00, and large ones with lakh and crore commas: ৳2,00,000, ৳12,50,000. Other currencies keep a comma every three digits: $1,250. Income starts with a plus sign.
- Say "You have", never "Available balance".
- Say "Moved, not spent" for card bills and moves between own accounts.
- Ask short questions: "Did you move ৳20,000 to yourself?"
- When a figure may be old, say so with its time: "You had, as of 12:14 pm".
- Before reading messages, say what is read, why, how long it is kept and where.

## The prototype

The [clickable prototype](https://claude.ai/artifact/PGiMAxxka7BrsxcDqHRmjw) and the [design system](https://claude.ai/artifact/HMcCCKp2nuZDpSe8u2G4ge) are in Mahin's Claude account. They open only for Mahin until shared. They can't be rebuilt from files yet, so they are the one part of the project that isn't in this repository.
