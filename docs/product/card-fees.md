# Card fee waivers

The reasons and examples behind rules CC8 to CC17 in the [requirements](requirements.md). What isn’t marked as decided is a suggestion.

**Decided by Mahin:** the app supports custom rules, and anyone can override a rule. Version 1 covers yearly card fee rules only.

## The idea

Every waiver has the same shape: reach a target within a year, and the bank drops the fee. So Sumbeam needs one kind of rule that people fill in for their own card, with no logic written for a particular bank.

Rules differ between cards of the same bank, and employer deals are usually private. The person’s own rule therefore always wins. A bank’s published rule is only a starting point, shown with its link and the date we read it. A later change on the bank’s page never overwrites what the person set.

## What banks here really do

| Way to waive | Example | What the person must do |
| --- | --- | --- |
| Number of purchases | [EBL Visa Signature Lite](https://ebl.com.bd/retail/eblcard/Visa-Signature-Lite-Credit-Card): 24 a year. [EBL Diners Club](https://www.ebl.com.bd/retail/eblcard/Diners-Club-Credit-Card): 18. | EBL doesn’t say. [Jamuna Bank](https://jamunabankbd.com/faqs/how-can-you-get-annual-fee-waived-for-your-credit-card/) wants 18, no late charges, and the customer to tell the branch. |
| Amount spent | [Standard Chartered Smart Platinum](https://sc.com/bd/credit-cards/visa-smart-platinum): above Tk 3 lakh between two fee dates. | Nothing. It is automatic from the second year. |
| Reward points | [BRAC Bank](https://brackweb.s3.ap-southeast-1.amazonaws.com/uploads/all/Updated_SOC_in_accordance_to_approval_Aug_20266a4cb2b5d81f9.pdf): any card, but the points needed aren’t published there. | Redeem in the Astha app or by phone. |
| Employer deal | The same BRAC document says these cards follow the terms of their own agreement. | Depends on the deal. |

The bank pages mostly don’t say when the year starts, whether refunds or bKash top-ups count, or whether the VAT on the fee is waived too. Sumbeam should say its number is its own count, not the bank’s.

## What the person fills in

1. **How is it waived?** Purchases, amount spent, reward points, or “I don’t pay a fee”. A card can have two ways, and either one is enough.
2. **What is the target?** For example, 24 purchases or Tk 100,000.
3. **When is the fee charged?** This sets the card’s year. “Not sure” is allowed.
4. **How far along are you?** At setup we can read about 90 days of messages, so we can’t see the whole year. The person gives a rough number or says “Not sure”, and we count from that day on.
5. **Do you have to ask the bank?** Yes, no or not sure.

## What counts

- **Counts:** shop, online and foreign purchases, with foreign ones valued in taka. A purchase paid in instalments counts once.
- **Doesn’t count:** cash withdrawals, fees, interest, card bill payments and adding money to bKash.
- **Refunds:** a refunded purchase comes off the year it was made in.
- **Another card on the same account:** we ask once whether its purchases count too.
- **Mistakes:** the person can include or exclude any single purchase, or correct the total.

## What the card page says

| Situation | Message |
| --- | --- |
| We know the start and the year | “17 of 24 purchases, 7 to go by 14 June” |
| Starting count not known | “At least 9 purchases”, with no “falling behind” warning |
| Fee date not known | The count, with no deadline |
| Two ways to waive | The one that is closer |
| Target reached | “Target reached by our count”, plus “Ask your bank to waive it” if they have to. Never “waived” yet. |
| Points | The balance the person typed, then “Redeem in your bank’s app” and an “I’ve redeemed” button |
| The fee is charged anyway | Target reached or points redeemed: “Ask the bank to reverse it”. No-fee card: “Has your deal ended?” |
| The fee is reversed | “Fee waived”. The reversal cancels the fee and isn’t income. |

The finished year stays visible until its fee is settled, while the new year starts counting.

## Reminders

- One when the person is falling behind, about 60 days before the end, and one more at 14 days if the target still isn’t met.
- One when it is time to redeem points or ask the bank.
- One if the fee is charged when it shouldn’t be.

The fee is always shown beside what is left to spend. Spending Tk 40,000 extra to avoid a Tk 5,000 fee is a bad deal, and the app should never push it.

## What belongs in the app

| When | What |
| --- | --- |
| Version 1 | Yearly card fee waivers, with rules anyone can write or change |
| Later | Monthly cashback minimums, welcome bonuses, minimum balances, points expiry, and a warning about government excise duty on bank balances |
| Already covered by “Coming up” | Paying the card in full by its due date, and DPS instalments |
| Leave out | Lounge visits, free ATM withdrawals and lists of card offers. Messages often don’t show them, or they aren’t about tracking money. |

Rules are stored in one general form from the start, so the later ones don’t need a redesign.

## How this was checked

Two independent agents researched bank rules and similar apps. A third rechecked the bank facts in the table and found them right, with some conditions that are now included. A fourth, with no background, tried to break the plan using eight example cards. That led to the “not sure” answers, the closed year staying visible, and the smaller version 1.

We read BRAC’s document directly. The other bank pages came through a tool that relays quotes, so the wording needs one more look before the app shows any of it.
