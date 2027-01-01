/// Every page of the setup. `setup_flow.dart` says what each one looks like and what comes after it.
enum SetupStep {
  /// Signing in, for new and old accounts alike.
  welcome,
  addToHomeScreen,

  // Signing in
  signIn,
  typeEmail,
  typeCode,

  /// For a backup file picked on the first page, in the apps.
  openBackup,

  /// For someone who goes back after signing in.
  signedIn,
  everythingIsBack,

  // A new account: what setting up brings, then bank emails or accounts added by hand
  newHere,
  gmail,
  emailStart,
  gmailRefused,
  otherMailbox,
  whichAccounts,

  // SMS, only for someone who is back on another phone
  sms,
}
