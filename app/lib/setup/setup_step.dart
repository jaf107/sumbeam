/// Every page of the setup. `setup_flow.dart` says what each one looks like and what comes after it.
enum SetupStep {
  welcome,
  addToHomeScreen,

  // Signing in
  signUp,
  signIn,
  typeEmail,
  typeCode,
  noAccount,
  everythingIsBack,

  // Part 1: bank emails
  gmail,
  gmailRefused,
  otherMailbox,
  readingEmails,
  emailsStopped,
  noBankEmails,

  // Part 2: accounts
  whichAccounts,
  amounts,

  // Part 3: SMS and interest
  bkash,
  sms,
  smsWorks,
  interest,

  // Part 4: the lock
  lock,
  choosePasscode,
  ready,
}
