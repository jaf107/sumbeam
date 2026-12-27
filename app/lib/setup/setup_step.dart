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

  /// For someone who goes back after signing in.
  signedIn,
  everythingIsBack,

  // Part 2: bank emails, or accounts added by hand
  gmail,
  emailStart,
  gmailRefused,
  otherMailbox,
  whichAccounts,

  // SMS, only for someone who is back on another phone
  sms,
  smsWorks,

  // Part 3: the lock
  lock,
  choosePasscode,
}
