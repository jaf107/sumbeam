# Halal and Regular

The reasons and examples behind section 7 of the [requirements](requirements.md). The rows marked 1 are decided for version 1, and Zakat for version 2. The other version numbers are suggestions.

**In both options the app records the same money, and the totals always match the bank. Halal changes how interest is labelled, what is set aside, and what the app helps with.**

## How the choice works

- Setup asks once: Halal or Regular. It can be changed in Settings at any time, and no data is lost. The choice can reveal religious belief, so the app asks for separate consent before saving it.
- Interest is never hidden. If a bank adds or takes it, the person needs to see it.
- The person decides what is halal. The app labels and calculates, but gives no religious rulings.

## What changes

| Area | Regular | Halal | Version |
| --- | --- | --- | --- |
| Interest a bank pays | Counts as income | Kept out of income and shown as “Interest to give away” until donated | 1 |
| Interest or late fees charged | An ordinary fee | Flagged as interest paid, with earlier card due reminders to help avoid it | 1 |
| Profit from an Islamic account | Counts as income | Counts as income, labelled profit | 1 |
| Investments and savings plans | All listed alike | Each marked halal, not halal or not sure by the person | 1 |
| Safe to spend | Money after bills and card dues | The same, minus interest waiting to be given away | 3 |
| Zakat | Off unless turned on | On, with the date, method and included assets chosen by the person | 2 |
| Loans | Interest shown apart from repayment | Interest-free by default; a loan with interest can still be recorded | 2 |
| Part of an investment’s earnings to give away | Not shown | Worked out from a percentage the person enters | 2 |
| Tax summary | Includes all interest | Includes all interest, because it is a record of what was received | 2 |

## Example

A bank adds Tk 300 interest to a savings account (a made-up amount).

- **Regular:** income goes up by Tk 300.
- **Halal:** the account balance still goes up by Tk 300, so it matches the bank. Income doesn’t change, and “Interest to give away” shows Tk 300. After a donation, the person marks it as given and it clears. The donation isn’t counted as spending.

## Why it works this way

- **Giving interest away:** one published [fiqh guide](https://fiqh.islamonline.net/en/navigating-bank-interest-and-zakah/) says bank interest should go to charity and should not be counted for Zakat.
- **Zakat needs choices:** scholars differ on the gold or silver threshold, and a 2023 article says Bangladesh had [no national guideline](https://thefinancialexpress.com.bd/views/columns/setting-national-zakat-guidelines). The app should ask, not assume.
- **Islamic cards are different:** Bangladesh Bank’s October 2026 guidelines replace card interest with [an interest-free loan and a service fee](https://www.dhakatribune.com/business/banks/421606/bb-issues-guidelines-for-shariah-based-islamic). A card therefore needs an “Islamic card” setting, so its service fee isn’t called interest.

## Before a public launch

Have a qualified scholar review the Halal option. Until then, avoid calling the app “Shariah-compliant”.

## Open questions

Which Islamic finance scholar could check that the Halal rules are right before a public launch?
