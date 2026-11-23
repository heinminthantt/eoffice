import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_my.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('my')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Secure Document Review'**
  String get appTitle;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get navDocuments;

  /// No description provided for @navNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get navNew;

  /// No description provided for @navAlerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get navAlerts;

  /// No description provided for @navInbox.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get navInbox;

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get navShare;

  /// No description provided for @navUsers.
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get navUsers;

  /// No description provided for @roleUploader.
  ///
  /// In en, this message translates to:
  /// **'Uploader'**
  String get roleUploader;

  /// No description provided for @roleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin — reviews assigned departments'**
  String get roleAdmin;

  /// No description provided for @roleSystem.
  ///
  /// In en, this message translates to:
  /// **'System admin — accounts only'**
  String get roleSystem;

  /// No description provided for @logoutT.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logoutT;

  /// No description provided for @securityT.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get securityT;

  /// No description provided for @officialOnly.
  ///
  /// In en, this message translates to:
  /// **'OFFICIAL USE ONLY'**
  String get officialOnly;

  /// No description provided for @internalOnly.
  ///
  /// In en, this message translates to:
  /// **'Secure Document Review · internal use only'**
  String get internalOnly;

  /// No description provided for @brandDocs.
  ///
  /// In en, this message translates to:
  /// **'DOCS'**
  String get brandDocs;

  /// No description provided for @brandSecureInternal.
  ///
  /// In en, this message translates to:
  /// **'SECURE · INTERNAL'**
  String get brandSecureInternal;

  /// No description provided for @clearSearchT.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearchT;

  /// No description provided for @cancelB.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelB;

  /// No description provided for @saveB.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveB;

  /// No description provided for @backB.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get backB;

  /// No description provided for @retryB.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retryB;

  /// No description provided for @loadFailT.
  ///
  /// In en, this message translates to:
  /// **'Something didn’t load'**
  String get loadFailT;

  /// No description provided for @deleteB.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteB;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcome;

  /// No description provided for @signinSub.
  ///
  /// In en, this message translates to:
  /// **'Sign in to continue your work.'**
  String get signinSub;

  /// No description provided for @emailL.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailL;

  /// No description provided for @emailHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. admin@sdr.local'**
  String get emailHint;

  /// No description provided for @passL.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passL;

  /// No description provided for @passHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get passHint;

  /// No description provided for @signin.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signin;

  /// No description provided for @forgotQ.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotQ;

  /// No description provided for @demoBox.
  ///
  /// In en, this message translates to:
  /// **'TRY A DEMO ACCOUNT'**
  String get demoBox;

  /// No description provided for @demoAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin demo'**
  String get demoAdmin;

  /// No description provided for @demoUploader.
  ///
  /// In en, this message translates to:
  /// **'Uploader demo'**
  String get demoUploader;

  /// No description provided for @brandHead.
  ///
  /// In en, this message translates to:
  /// **'Secure Document Review'**
  String get brandHead;

  /// No description provided for @brandSub.
  ///
  /// In en, this message translates to:
  /// **'The official channel for submitting, reviewing, and returning government documents — every step tracked.'**
  String get brandSub;

  /// No description provided for @trust1.
  ///
  /// In en, this message translates to:
  /// **'Role-based access · full audit trail'**
  String get trust1;

  /// No description provided for @trust2.
  ///
  /// In en, this message translates to:
  /// **'Annotations flattened into the official PDF'**
  String get trust2;

  /// No description provided for @trust3.
  ///
  /// In en, this message translates to:
  /// **'Screenshot protection on sensitive screens'**
  String get trust3;

  /// No description provided for @compactTag.
  ///
  /// In en, this message translates to:
  /// **'Government Document Management System'**
  String get compactTag;

  /// No description provided for @enterBoth.
  ///
  /// In en, this message translates to:
  /// **'Please enter your email and password.'**
  String get enterBoth;

  /// No description provided for @noServer.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the server. Please check your connection and try again.'**
  String get noServer;

  /// No description provided for @otpTitle.
  ///
  /// In en, this message translates to:
  /// **'Check your phone'**
  String get otpTitle;

  /// No description provided for @otpSub.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code sent by SMS. It expires in 10 minutes.'**
  String get otpSub;

  /// No description provided for @verifyBtn.
  ///
  /// In en, this message translates to:
  /// **'Verify & sign in'**
  String get verifyBtn;

  /// No description provided for @backResend.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in (resends a fresh code)'**
  String get backResend;

  /// No description provided for @code6err.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code.'**
  String get code6err;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Session expired. Please sign in again.'**
  String get sessionExpired;

  /// No description provided for @forgotTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get forgotTitle;

  /// No description provided for @forgotSub1.
  ///
  /// In en, this message translates to:
  /// **'We’ll email you a 6-digit reset code.'**
  String get forgotSub1;

  /// No description provided for @forgotSub2.
  ///
  /// In en, this message translates to:
  /// **'Enter the code from your email plus a new password.'**
  String get forgotSub2;

  /// No description provided for @acctEmail.
  ///
  /// In en, this message translates to:
  /// **'Account email'**
  String get acctEmail;

  /// No description provided for @sendCodeBtn.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get sendCodeBtn;

  /// No description provided for @resetBtn.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetBtn;

  /// No description provided for @backSignin.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in'**
  String get backSignin;

  /// No description provided for @emailRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your account email.'**
  String get emailRequired;

  /// No description provided for @resetDone.
  ///
  /// In en, this message translates to:
  /// **'Password reset. Please sign in.'**
  String get resetDone;

  /// No description provided for @secTitle.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get secTitle;

  /// No description provided for @secSub.
  ///
  /// In en, this message translates to:
  /// **'Password and two-factor sign-in.'**
  String get secSub;

  /// No description provided for @changePw.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePw;

  /// No description provided for @curPw.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get curPw;

  /// No description provided for @newPw.
  ///
  /// In en, this message translates to:
  /// **'New password (8+ chars)'**
  String get newPw;

  /// No description provided for @confirmPw.
  ///
  /// In en, this message translates to:
  /// **'Confirm new password'**
  String get confirmPw;

  /// No description provided for @pwChanged.
  ///
  /// In en, this message translates to:
  /// **'Password changed.'**
  String get pwChanged;

  /// No description provided for @pwShort.
  ///
  /// In en, this message translates to:
  /// **'New password must be at least 8 characters.'**
  String get pwShort;

  /// No description provided for @pwMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get pwMismatch;

  /// No description provided for @smsTitle.
  ///
  /// In en, this message translates to:
  /// **'SMS two-factor'**
  String get smsTitle;

  /// No description provided for @onB.
  ///
  /// In en, this message translates to:
  /// **'ON'**
  String get onB;

  /// No description provided for @offB.
  ///
  /// In en, this message translates to:
  /// **'OFF'**
  String get offB;

  /// No description provided for @onDesc.
  ///
  /// In en, this message translates to:
  /// **'Signing in asks for an SMS code sent to {phone}.'**
  String onDesc(String phone);

  /// No description provided for @onDescNoPhone.
  ///
  /// In en, this message translates to:
  /// **'Signing in asks for an SMS code.'**
  String get onDescNoPhone;

  /// No description provided for @offDesc.
  ///
  /// In en, this message translates to:
  /// **'Add an SMS code step after your password.'**
  String get offDesc;

  /// No description provided for @phoneHint.
  ///
  /// In en, this message translates to:
  /// **'Phone (+959…)'**
  String get phoneHint;

  /// No description provided for @phoneBad.
  ///
  /// In en, this message translates to:
  /// **'Enter your phone number in +959… format.'**
  String get phoneBad;

  /// No description provided for @codeSent.
  ///
  /// In en, this message translates to:
  /// **'Code sent by SMS. Enter it below.'**
  String get codeSent;

  /// No description provided for @codeHint.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get codeHint;

  /// No description provided for @confirmEnable.
  ///
  /// In en, this message translates to:
  /// **'Confirm & enable'**
  String get confirmEnable;

  /// No description provided for @turnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off 2FA'**
  String get turnOff;

  /// No description provided for @disableHint.
  ///
  /// In en, this message translates to:
  /// **'Confirm with your password'**
  String get disableHint;

  /// No description provided for @enabledOk.
  ///
  /// In en, this message translates to:
  /// **'Two-factor authentication is on.'**
  String get enabledOk;

  /// No description provided for @disabledOk.
  ///
  /// In en, this message translates to:
  /// **'Two-factor authentication is off.'**
  String get disabledOk;

  /// No description provided for @greetMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get greetMorning;

  /// No description provided for @greetAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get greetAfternoon;

  /// No description provided for @greetEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get greetEvening;

  /// No description provided for @todaySub.
  ///
  /// In en, this message translates to:
  /// **'here is where your documents stand.'**
  String get todaySub;

  /// No description provided for @draftsCard.
  ///
  /// In en, this message translates to:
  /// **'Drafts to finish'**
  String get draftsCard;

  /// No description provided for @reviewerCard.
  ///
  /// In en, this message translates to:
  /// **'With the reviewer'**
  String get reviewerCard;

  /// No description provided for @reviewedCard.
  ///
  /// In en, this message translates to:
  /// **'Reviewed & returned'**
  String get reviewedCard;

  /// No description provided for @recentDocs.
  ///
  /// In en, this message translates to:
  /// **'Recent documents'**
  String get recentDocs;

  /// No description provided for @viewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get viewAll;

  /// No description provided for @noDocs.
  ///
  /// In en, this message translates to:
  /// **'No documents yet'**
  String get noDocs;

  /// No description provided for @noDocsSub.
  ///
  /// In en, this message translates to:
  /// **'Upload your first PDF and it will appear here.'**
  String get noDocsSub;

  /// No description provided for @uploadDoc.
  ///
  /// In en, this message translates to:
  /// **'Upload a document'**
  String get uploadDoc;

  /// No description provided for @uploadCta.
  ///
  /// In en, this message translates to:
  /// **'Upload a new document'**
  String get uploadCta;

  /// No description provided for @uploadCtaSub.
  ///
  /// In en, this message translates to:
  /// **'PDF up to 50 MB — takes about a minute'**
  String get uploadCtaSub;

  /// No description provided for @unreadN.
  ///
  /// In en, this message translates to:
  /// **'You have {count} unread notification{count, plural, =1{} other{s}}.'**
  String unreadN(int count);

  /// No description provided for @reviewsFirst.
  ///
  /// In en, this message translates to:
  /// **'Reviews and returns show up here first.'**
  String get reviewsFirst;

  /// No description provided for @openB.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openB;

  /// No description provided for @inboxT.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get inboxT;

  /// No description provided for @docsWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Documents waiting for review appear here.} =1{1 document waiting.} other{{count} documents waiting.}}'**
  String docsWaiting(int count);

  /// No description provided for @caughtUp.
  ///
  /// In en, this message translates to:
  /// **'All caught up'**
  String get caughtUp;

  /// No description provided for @noMatch.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches these filters. New submissions will land here.'**
  String get noMatch;

  /// No description provided for @needAction.
  ///
  /// In en, this message translates to:
  /// **'Needs action'**
  String get needAction;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @allCats.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allCats;

  /// No description provided for @allDepts.
  ///
  /// In en, this message translates to:
  /// **'All departments'**
  String get allDepts;

  /// No description provided for @markAll.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get markAll;

  /// No description provided for @searchDocs.
  ///
  /// In en, this message translates to:
  /// **'Search ID, title, department…'**
  String get searchDocs;

  /// No description provided for @idH.
  ///
  /// In en, this message translates to:
  /// **'ID'**
  String get idH;

  /// No description provided for @summaryH.
  ///
  /// In en, this message translates to:
  /// **'SUMMARY'**
  String get summaryH;

  /// No description provided for @deptH.
  ///
  /// In en, this message translates to:
  /// **'DEPARTMENT'**
  String get deptH;

  /// No description provided for @stateH.
  ///
  /// In en, this message translates to:
  /// **'STATE'**
  String get stateH;

  /// No description provided for @submittedH.
  ///
  /// In en, this message translates to:
  /// **'SUBMITTED'**
  String get submittedH;

  /// No description provided for @noIssues.
  ///
  /// In en, this message translates to:
  /// **'No issues match. New submissions land here.'**
  String get noIssues;

  /// No description provided for @reviewB.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get reviewB;

  /// No description provided for @viewB.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get viewB;

  /// No description provided for @trashAskT.
  ///
  /// In en, this message translates to:
  /// **'Move to trash?'**
  String get trashAskT;

  /// No description provided for @trashAskM.
  ///
  /// In en, this message translates to:
  /// **'“{title}” will be removed from the inbox and moved to Trash. It can be restored from the Documents page.'**
  String trashAskM(String title);

  /// No description provided for @trashB.
  ///
  /// In en, this message translates to:
  /// **'Move to trash'**
  String get trashB;

  /// No description provided for @openArrow.
  ///
  /// In en, this message translates to:
  /// **'Open →'**
  String get openArrow;

  /// No description provided for @usersT.
  ///
  /// In en, this message translates to:
  /// **'Users & Access'**
  String get usersT;

  /// No description provided for @accountsSub.
  ///
  /// In en, this message translates to:
  /// **'Accounts and department assignments.'**
  String get accountsSub;

  /// No description provided for @accountsN.
  ///
  /// In en, this message translates to:
  /// **'{count} account{count, plural, =1{} other{s}}.'**
  String accountsN(int count);

  /// No description provided for @createAcc.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAcc;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @tempPw.
  ///
  /// In en, this message translates to:
  /// **'Temporary password (8+ chars)'**
  String get tempPw;

  /// No description provided for @roleUp.
  ///
  /// In en, this message translates to:
  /// **'Uploader — sends to their admin'**
  String get roleUp;

  /// No description provided for @homeDept.
  ///
  /// In en, this message translates to:
  /// **'Home department'**
  String get homeDept;

  /// No description provided for @managesDepts.
  ///
  /// In en, this message translates to:
  /// **'Manages departments'**
  String get managesDepts;

  /// No description provided for @createdOk.
  ///
  /// In en, this message translates to:
  /// **'Account created.'**
  String get createdOk;

  /// No description provided for @assignT.
  ///
  /// In en, this message translates to:
  /// **'DEPARTMENT ASSIGNMENTS'**
  String get assignT;

  /// No description provided for @assignSub.
  ///
  /// In en, this message translates to:
  /// **'Saving replaces the admin’s set at once — removed departments become inaccessible immediately.'**
  String get assignSub;

  /// No description provided for @savingB.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get savingB;

  /// No description provided for @noAdmins.
  ///
  /// In en, this message translates to:
  /// **'No admin accounts yet.'**
  String get noAdmins;

  /// No description provided for @allAccs.
  ///
  /// In en, this message translates to:
  /// **'ALL ACCOUNTS'**
  String get allAccs;

  /// No description provided for @noDepts.
  ///
  /// In en, this message translates to:
  /// **'No departments'**
  String get noDepts;

  /// No description provided for @noDept.
  ///
  /// In en, this message translates to:
  /// **'No department'**
  String get noDept;

  /// No description provided for @activateB.
  ///
  /// In en, this message translates to:
  /// **'Activate'**
  String get activateB;

  /// No description provided for @deactivateB.
  ///
  /// In en, this message translates to:
  /// **'Deactivate'**
  String get deactivateB;

  /// No description provided for @activatedM.
  ///
  /// In en, this message translates to:
  /// **'{name} activated.'**
  String activatedM(String name);

  /// No description provided for @deactivatedM.
  ///
  /// In en, this message translates to:
  /// **'{name} deactivated.'**
  String deactivatedM(String name);

  /// No description provided for @assignedOk.
  ///
  /// In en, this message translates to:
  /// **'Departments updated for {name}.'**
  String assignedOk(String name);

  /// No description provided for @pickHome.
  ///
  /// In en, this message translates to:
  /// **'Pick a home department for the uploader.'**
  String get pickHome;

  /// No description provided for @credsRequired.
  ///
  /// In en, this message translates to:
  /// **'Name, valid email and 8+ char password required.'**
  String get credsRequired;

  /// No description provided for @shareT.
  ///
  /// In en, this message translates to:
  /// **'Share with departments'**
  String get shareT;

  /// No description provided for @shareSub.
  ///
  /// In en, this message translates to:
  /// **'FYI broadcast to your departments — read-only, skips the review queue.'**
  String get shareSub;

  /// No description provided for @titleL.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get titleL;

  /// No description provided for @titleHint.
  ///
  /// In en, this message translates to:
  /// **'What is this about?'**
  String get titleHint;

  /// No description provided for @catL.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get catL;

  /// No description provided for @deptsL.
  ///
  /// In en, this message translates to:
  /// **'Departments'**
  String get deptsL;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @clearAllB.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get clearAllB;

  /// No description provided for @pdfL.
  ///
  /// In en, this message translates to:
  /// **'PDF file'**
  String get pdfL;

  /// No description provided for @pdfPick.
  ///
  /// In en, this message translates to:
  /// **'Choose PDF file… (up to 50 MB)'**
  String get pdfPick;

  /// No description provided for @shareB.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareB;

  /// No description provided for @shareN.
  ///
  /// In en, this message translates to:
  /// **'Share with {count}.'**
  String shareN(int count);

  /// No description provided for @backInbox.
  ///
  /// In en, this message translates to:
  /// **'Back to inbox'**
  String get backInbox;

  /// No description provided for @sharedOk.
  ///
  /// In en, this message translates to:
  /// **'Shared with the selected departments.'**
  String get sharedOk;

  /// No description provided for @errTitle.
  ///
  /// In en, this message translates to:
  /// **'Title is required.'**
  String get errTitle;

  /// No description provided for @errCat.
  ///
  /// In en, this message translates to:
  /// **'Pick a category.'**
  String get errCat;

  /// No description provided for @errDepts.
  ///
  /// In en, this message translates to:
  /// **'Tick at least one department.'**
  String get errDepts;

  /// No description provided for @errPdf.
  ///
  /// In en, this message translates to:
  /// **'Attach a PDF file.'**
  String get errPdf;

  /// No description provided for @errBig.
  ///
  /// In en, this message translates to:
  /// **'PDF exceeds 50 MB limit'**
  String get errBig;

  /// No description provided for @errHeader.
  ///
  /// In en, this message translates to:
  /// **'Invalid PDF file header'**
  String get errHeader;

  /// No description provided for @myDocs.
  ///
  /// In en, this message translates to:
  /// **'My Documents'**
  String get myDocs;

  /// No description provided for @allDocs.
  ///
  /// In en, this message translates to:
  /// **'All Documents'**
  String get allDocs;

  /// No description provided for @docsSub.
  ///
  /// In en, this message translates to:
  /// **'Find, open, and track every document.'**
  String get docsSub;

  /// No description provided for @newB.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newB;

  /// No description provided for @tabDrafts.
  ///
  /// In en, this message translates to:
  /// **'Drafts'**
  String get tabDrafts;

  /// No description provided for @tabSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get tabSubmitted;

  /// No description provided for @tabReview.
  ///
  /// In en, this message translates to:
  /// **'Under review'**
  String get tabReview;

  /// No description provided for @tabReviewed.
  ///
  /// In en, this message translates to:
  /// **'Reviewed'**
  String get tabReviewed;

  /// No description provided for @tabTrash.
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get tabTrash;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search title or document number…'**
  String get searchHint;

  /// No description provided for @catF.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get catF;

  /// No description provided for @deptF.
  ///
  /// In en, this message translates to:
  /// **'Department'**
  String get deptF;

  /// No description provided for @resetF.
  ///
  /// In en, this message translates to:
  /// **'Reset filters'**
  String get resetF;

  /// No description provided for @foundN.
  ///
  /// In en, this message translates to:
  /// **'{count} document{count, plural, =1{} other{s}} found'**
  String foundN(int count);

  /// No description provided for @trashEmptyT.
  ///
  /// In en, this message translates to:
  /// **'Trash is empty'**
  String get trashEmptyT;

  /// No description provided for @trashEmptyS.
  ///
  /// In en, this message translates to:
  /// **'Deleted documents will appear here.'**
  String get trashEmptyS;

  /// No description provided for @noneFoundT.
  ///
  /// In en, this message translates to:
  /// **'No documents found'**
  String get noneFoundT;

  /// No description provided for @noneFoundS.
  ///
  /// In en, this message translates to:
  /// **'Try a different search or clear the filters.'**
  String get noneFoundS;

  /// No description provided for @clearF.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearF;

  /// No description provided for @inTrashV.
  ///
  /// In en, this message translates to:
  /// **'In trash'**
  String get inTrashV;

  /// No description provided for @restoreB.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restoreB;

  /// No description provided for @restoreT.
  ///
  /// In en, this message translates to:
  /// **'Restore document?'**
  String get restoreT;

  /// No description provided for @restoreM.
  ///
  /// In en, this message translates to:
  /// **'“{title}” will be moved back to your documents with its previous status.'**
  String restoreM(String title);

  /// No description provided for @deleteT.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently?'**
  String get deleteT;

  /// No description provided for @deleteM.
  ///
  /// In en, this message translates to:
  /// **'“{title}” and all of its files will be destroyed. This cannot be undone.'**
  String deleteM(String title);

  /// No description provided for @deleteForever.
  ///
  /// In en, this message translates to:
  /// **'Delete forever'**
  String get deleteForever;

  /// No description provided for @titleH.
  ///
  /// In en, this message translates to:
  /// **'TITLE'**
  String get titleH;

  /// No description provided for @updatedH.
  ///
  /// In en, this message translates to:
  /// **'UPDATED'**
  String get updatedH;

  /// No description provided for @newDocT.
  ///
  /// In en, this message translates to:
  /// **'New Document'**
  String get newDocT;

  /// No description provided for @newDocS.
  ///
  /// In en, this message translates to:
  /// **'Fill in the details and attach your PDF.'**
  String get newDocS;

  /// No description provided for @docTitleL.
  ///
  /// In en, this message translates to:
  /// **'Document Title'**
  String get docTitleL;

  /// No description provided for @docTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Enter document title'**
  String get docTitleHint;

  /// No description provided for @goesTo.
  ///
  /// In en, this message translates to:
  /// **'Goes to {dept} — your admin reviews it there.'**
  String goesTo(String dept);

  /// No description provided for @goesToUnknown.
  ///
  /// In en, this message translates to:
  /// **'Goes to your department — your admin reviews it there.'**
  String get goesToUnknown;

  /// No description provided for @saveDraftB.
  ///
  /// In en, this message translates to:
  /// **'Save Draft'**
  String get saveDraftB;

  /// No description provided for @savedDraftM.
  ///
  /// In en, this message translates to:
  /// **'Document saved as draft'**
  String get savedDraftM;

  /// No description provided for @titleReq.
  ///
  /// In en, this message translates to:
  /// **'Document Title is required'**
  String get titleReq;

  /// No description provided for @catReq.
  ///
  /// In en, this message translates to:
  /// **'Please select a category'**
  String get catReq;

  /// No description provided for @pdfReq.
  ///
  /// In en, this message translates to:
  /// **'Please attach a PDF file'**
  String get pdfReq;

  /// No description provided for @pdfBig.
  ///
  /// In en, this message translates to:
  /// **'PDF exceeds 50 MB'**
  String get pdfBig;

  /// No description provided for @pdfBad.
  ///
  /// In en, this message translates to:
  /// **'Invalid PDF'**
  String get pdfBad;

  /// No description provided for @editDraftT.
  ///
  /// In en, this message translates to:
  /// **'Edit draft'**
  String get editDraftT;

  /// No description provided for @replacePdf.
  ///
  /// In en, this message translates to:
  /// **'Replace PDF'**
  String get replacePdf;

  /// No description provided for @optionalT.
  ///
  /// In en, this message translates to:
  /// **'(optional)'**
  String get optionalT;

  /// No description provided for @currentFile.
  ///
  /// In en, this message translates to:
  /// **'Current file: {name}'**
  String currentFile(String name);

  /// No description provided for @changesSavedM.
  ///
  /// In en, this message translates to:
  /// **'Changes saved'**
  String get changesSavedM;

  /// No description provided for @titleRequired.
  ///
  /// In en, this message translates to:
  /// **'Document title is required'**
  String get titleRequired;

  /// No description provided for @detailDept.
  ///
  /// In en, this message translates to:
  /// **'DEPARTMENT'**
  String get detailDept;

  /// No description provided for @noVersions.
  ///
  /// In en, this message translates to:
  /// **'No versions recorded.'**
  String get noVersions;

  /// No description provided for @viewOriginal.
  ///
  /// In en, this message translates to:
  /// **'View Original PDF'**
  String get viewOriginal;

  /// No description provided for @viewReviewed.
  ///
  /// In en, this message translates to:
  /// **'View Reviewed PDF'**
  String get viewReviewed;

  /// No description provided for @submitReview.
  ///
  /// In en, this message translates to:
  /// **'Submit for Review'**
  String get submitReview;

  /// No description provided for @submittedReview.
  ///
  /// In en, this message translates to:
  /// **'Submitted for review'**
  String get submittedReview;

  /// No description provided for @uploadNewVersion.
  ///
  /// In en, this message translates to:
  /// **'Upload New Version'**
  String get uploadNewVersion;

  /// No description provided for @newVersionDone.
  ///
  /// In en, this message translates to:
  /// **'New version uploaded'**
  String get newVersionDone;

  /// No description provided for @saveChangesB.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChangesB;

  /// No description provided for @annotateFirst.
  ///
  /// In en, this message translates to:
  /// **'Draw at least one annotation before saving'**
  String get annotateFirst;

  /// No description provided for @reviewSaved.
  ///
  /// In en, this message translates to:
  /// **'Review saved — PDF will be flattened server-side'**
  String get reviewSaved;

  /// No description provided for @loadingDoc.
  ///
  /// In en, this message translates to:
  /// **'Loading document…'**
  String get loadingDoc;

  /// No description provided for @noDoc.
  ///
  /// In en, this message translates to:
  /// **'No document loaded'**
  String get noDoc;

  /// No description provided for @notifT.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifT;

  /// No description provided for @notifSub.
  ///
  /// In en, this message translates to:
  /// **'Reviews, returns, and updates.'**
  String get notifSub;

  /// No description provided for @markAllReadB.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get markAllReadB;

  /// No description provided for @noNotifT.
  ///
  /// In en, this message translates to:
  /// **'No notifications'**
  String get noNotifT;

  /// No description provided for @noNotifSub.
  ///
  /// In en, this message translates to:
  /// **'You’re all caught up. New activity will appear here.'**
  String get noNotifSub;

  /// No description provided for @manageDeptsT.
  ///
  /// In en, this message translates to:
  /// **'Manage Departments'**
  String get manageDeptsT;

  /// No description provided for @addDept.
  ///
  /// In en, this message translates to:
  /// **'Add department'**
  String get addDept;

  /// No description provided for @nameL.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get nameL;

  /// No description provided for @codeL.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get codeL;

  /// No description provided for @orderL.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get orderL;

  /// No description provided for @addB.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addB;

  /// No description provided for @editB.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editB;

  /// No description provided for @activeT.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activeT;

  /// No description provided for @inactiveT.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get inactiveT;

  /// No description provided for @editDeptT.
  ///
  /// In en, this message translates to:
  /// **'Edit department'**
  String get editDeptT;

  /// No description provided for @deleteDeptT.
  ///
  /// In en, this message translates to:
  /// **'Delete department?'**
  String get deleteDeptT;

  /// No description provided for @deleteDeptM.
  ///
  /// In en, this message translates to:
  /// **'“{name}” will be permanently removed. Departments used by documents or users cannot be deleted — deactivate them instead.'**
  String deleteDeptM(String name);

  /// No description provided for @createdM.
  ///
  /// In en, this message translates to:
  /// **'Department created successfully.'**
  String get createdM;

  /// No description provided for @updatedM.
  ///
  /// In en, this message translates to:
  /// **'Department updated successfully.'**
  String get updatedM;

  /// No description provided for @deletedM.
  ///
  /// In en, this message translates to:
  /// **'Department deleted.'**
  String get deletedM;

  /// No description provided for @noDeptsFound.
  ///
  /// In en, this message translates to:
  /// **'No departments found.'**
  String get noDeptsFound;

  /// No description provided for @manageCatsT.
  ///
  /// In en, this message translates to:
  /// **'Manage Categories'**
  String get manageCatsT;

  /// No description provided for @addCat.
  ///
  /// In en, this message translates to:
  /// **'Add category'**
  String get addCat;

  /// No description provided for @editCatT.
  ///
  /// In en, this message translates to:
  /// **'Edit category'**
  String get editCatT;

  /// No description provided for @deleteCatT.
  ///
  /// In en, this message translates to:
  /// **'Delete category?'**
  String get deleteCatT;

  /// No description provided for @deleteCatM.
  ///
  /// In en, this message translates to:
  /// **'“{name}” will be permanently removed.'**
  String deleteCatM(String name);

  /// No description provided for @noCatsFound.
  ///
  /// In en, this message translates to:
  /// **'No categories found.'**
  String get noCatsFound;

  /// No description provided for @adminDashT.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get adminDashT;

  /// No description provided for @needsActionC.
  ///
  /// In en, this message translates to:
  /// **'Needs action'**
  String get needsActionC;

  /// No description provided for @archiveC.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archiveC;

  /// No description provided for @totalDocs.
  ///
  /// In en, this message translates to:
  /// **'Total documents'**
  String get totalDocs;

  /// No description provided for @openInbox.
  ///
  /// In en, this message translates to:
  /// **'Open Inbox'**
  String get openInbox;

  /// No description provided for @sessionTimeout.
  ///
  /// In en, this message translates to:
  /// **'Session timed out (15m idle)'**
  String get sessionTimeout;

  /// No description provided for @blockedDev.
  ///
  /// In en, this message translates to:
  /// **'This device is not allowed (root/jailbreak detected).'**
  String get blockedDev;

  /// No description provided for @langName.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get langName;

  /// No description provided for @switchLang.
  ///
  /// In en, this message translates to:
  /// **'Switch to Burmese'**
  String get switchLang;

  /// No description provided for @stateDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get stateDraft;

  /// No description provided for @stateSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get stateSubmitted;

  /// No description provided for @stateReview.
  ///
  /// In en, this message translates to:
  /// **'Under review'**
  String get stateReview;

  /// No description provided for @stateReviewed.
  ///
  /// In en, this message translates to:
  /// **'Reviewed'**
  String get stateReviewed;

  /// No description provided for @stateTrash.
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get stateTrash;

  /// No description provided for @newTag.
  ///
  /// In en, this message translates to:
  /// **'NEW'**
  String get newTag;

  /// No description provided for @pageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {last} · {total} total'**
  String pageOf(int page, int last, int total);

  /// No description provided for @prevB.
  ///
  /// In en, this message translates to:
  /// **'← Prev'**
  String get prevB;

  /// No description provided for @nextB.
  ///
  /// In en, this message translates to:
  /// **'Next →'**
  String get nextB;

  /// No description provided for @markAllReadN.
  ///
  /// In en, this message translates to:
  /// **'Mark all read ({count})'**
  String markAllReadN(int count);

  /// No description provided for @needActionN.
  ///
  /// In en, this message translates to:
  /// **'Needs action ({count})'**
  String needActionN(int count);

  /// No description provided for @archiveN.
  ///
  /// In en, this message translates to:
  /// **'Archive ({count})'**
  String archiveN(int count);

  /// No description provided for @allCatsN.
  ///
  /// In en, this message translates to:
  /// **'All categories ({count})'**
  String allCatsN(int count);

  /// No description provided for @allDeptsN.
  ///
  /// In en, this message translates to:
  /// **'All departments ({count})'**
  String allDeptsN(int count);

  /// No description provided for @uploadB.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get uploadB;

  /// No description provided for @catT.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get catT;

  /// No description provided for @deptT.
  ///
  /// In en, this message translates to:
  /// **'Departments'**
  String get deptT;

  /// No description provided for @metaCategory.
  ///
  /// In en, this message translates to:
  /// **'CATEGORY'**
  String get metaCategory;

  /// No description provided for @metaUploader.
  ///
  /// In en, this message translates to:
  /// **'UPLOADER'**
  String get metaUploader;

  /// No description provided for @metaVersion.
  ///
  /// In en, this message translates to:
  /// **'VERSION'**
  String get metaVersion;

  /// No description provided for @versionHistory.
  ///
  /// In en, this message translates to:
  /// **'Version History'**
  String get versionHistory;

  /// No description provided for @vhVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get vhVersion;

  /// No description provided for @vhFile.
  ///
  /// In en, this message translates to:
  /// **'Filename'**
  String get vhFile;

  /// No description provided for @vhSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get vhSize;

  /// No description provided for @vhUploaded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded'**
  String get vhUploaded;

  /// No description provided for @vhStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get vhStatus;

  /// No description provided for @choosePdf.
  ///
  /// In en, this message translates to:
  /// **'Choose PDF file…'**
  String get choosePdf;

  /// No description provided for @docNotFound.
  ///
  /// In en, this message translates to:
  /// **'Document not found'**
  String get docNotFound;

  /// No description provided for @trashDetailM.
  ///
  /// In en, this message translates to:
  /// **'“{title}” will be moved to the Trash tab. It can be restored later.'**
  String trashDetailM(String title);

  /// No description provided for @catCreatedM.
  ///
  /// In en, this message translates to:
  /// **'Category created successfully.'**
  String get catCreatedM;

  /// No description provided for @catUpdatedM.
  ///
  /// In en, this message translates to:
  /// **'Category updated successfully.'**
  String get catUpdatedM;

  /// No description provided for @catDeletedM.
  ///
  /// In en, this message translates to:
  /// **'Category deleted.'**
  String get catDeletedM;

  /// No description provided for @dashTitle.
  ///
  /// In en, this message translates to:
  /// **'Administrator Dashboard'**
  String get dashTitle;

  /// No description provided for @dashSub.
  ///
  /// In en, this message translates to:
  /// **'System overview and quick actions.'**
  String get dashSub;

  /// No description provided for @statTotal.
  ///
  /// In en, this message translates to:
  /// **'Total documents'**
  String get statTotal;

  /// No description provided for @statPending.
  ///
  /// In en, this message translates to:
  /// **'Pending review'**
  String get statPending;

  /// No description provided for @statReviewed.
  ///
  /// In en, this message translates to:
  /// **'Reviewed'**
  String get statReviewed;

  /// No description provided for @statUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread alerts'**
  String get statUnread;

  /// No description provided for @viewReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read only'**
  String get viewReadOnly;

  /// No description provided for @viewReviewedRO.
  ///
  /// In en, this message translates to:
  /// **'Reviewed — read only'**
  String get viewReviewedRO;

  /// No description provided for @unsavedNotes.
  ///
  /// In en, this message translates to:
  /// **'Unsaved annotations'**
  String get unsavedNotes;

  /// No description provided for @saveReviewB.
  ///
  /// In en, this message translates to:
  /// **'Save Review'**
  String get saveReviewB;

  /// No description provided for @reviewedPdfB.
  ///
  /// In en, this message translates to:
  /// **'Reviewed PDF'**
  String get reviewedPdfB;

  /// No description provided for @pdfB.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get pdfB;

  /// No description provided for @prevPageT.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get prevPageT;

  /// No description provided for @nextPageT.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get nextPageT;

  /// No description provided for @toolPan.
  ///
  /// In en, this message translates to:
  /// **'Pan / scroll'**
  String get toolPan;

  /// No description provided for @toolPen.
  ///
  /// In en, this message translates to:
  /// **'Pen — tap again for colors'**
  String get toolPen;

  /// No description provided for @toolHigh.
  ///
  /// In en, this message translates to:
  /// **'Highlighter — tap again for colors'**
  String get toolHigh;

  /// No description provided for @toolLine.
  ///
  /// In en, this message translates to:
  /// **'Straight line — tap again for colors'**
  String get toolLine;

  /// No description provided for @toolRect.
  ///
  /// In en, this message translates to:
  /// **'Rectangle — tap again for colors'**
  String get toolRect;

  /// No description provided for @toolText.
  ///
  /// In en, this message translates to:
  /// **'Text note — tap a page to place it'**
  String get toolText;

  /// No description provided for @toolAnnotate.
  ///
  /// In en, this message translates to:
  /// **'Annotate'**
  String get toolAnnotate;

  /// No description provided for @toolDoneAnnotating.
  ///
  /// In en, this message translates to:
  /// **'Done annotating'**
  String get toolDoneAnnotating;

  /// No description provided for @textNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Add text note'**
  String get textNoteTitle;

  /// No description provided for @textNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Type the note'**
  String get textNoteHint;

  /// No description provided for @toolEraser.
  ///
  /// In en, this message translates to:
  /// **'Eraser'**
  String get toolEraser;

  /// No description provided for @toolUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get toolUndo;

  /// No description provided for @toolRedo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get toolRedo;

  /// No description provided for @zoomOutT.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get zoomOutT;

  /// No description provided for @zoomInT.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get zoomInT;

  /// No description provided for @markReadB.
  ///
  /// In en, this message translates to:
  /// **'Mark read'**
  String get markReadB;

  /// No description provided for @addDeptH.
  ///
  /// In en, this message translates to:
  /// **'ADD DEPARTMENT'**
  String get addDeptH;

  /// No description provided for @addCatH.
  ///
  /// In en, this message translates to:
  /// **'ADD CATEGORY'**
  String get addCatH;

  /// No description provided for @resetZoomT.
  ///
  /// In en, this message translates to:
  /// **'Reset zoom to 100%'**
  String get resetZoomT;

  /// No description provided for @fullscrT.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen'**
  String get fullscrT;

  /// No description provided for @exitFullscrT.
  ///
  /// In en, this message translates to:
  /// **'Exit fullscreen'**
  String get exitFullscrT;

  /// No description provided for @colorHdr.
  ///
  /// In en, this message translates to:
  /// **'COLOR'**
  String get colorHdr;

  /// No description provided for @widthHdr.
  ///
  /// In en, this message translates to:
  /// **'WIDTH'**
  String get widthHdr;

  /// No description provided for @strokeHdr.
  ///
  /// In en, this message translates to:
  /// **'STROKE SIZE'**
  String get strokeHdr;

  /// No description provided for @colorRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get colorRed;

  /// No description provided for @colorBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get colorBlack;

  /// No description provided for @colorBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get colorBlue;

  /// No description provided for @colorGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get colorGreen;

  /// No description provided for @colorYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get colorYellow;

  /// No description provided for @takeoverT.
  ///
  /// In en, this message translates to:
  /// **'Move departments?'**
  String get takeoverT;

  /// No description provided for @takeoverM.
  ///
  /// In en, this message translates to:
  /// **'These are held by other admins. Moving reassigns them to {name} in one go:'**
  String takeoverM(String name);

  /// No description provided for @takeoverB.
  ///
  /// In en, this message translates to:
  /// **'Move them'**
  String get takeoverB;

  /// No description provided for @heldBy.
  ///
  /// In en, this message translates to:
  /// **'held by {name}'**
  String heldBy(String name);

  /// No description provided for @editAccT.
  ///
  /// In en, this message translates to:
  /// **'Edit account'**
  String get editAccT;

  /// No description provided for @phoneOpt.
  ///
  /// In en, this message translates to:
  /// **'Phone (optional, +959…)'**
  String get phoneOpt;

  /// No description provided for @newPwOpt.
  ///
  /// In en, this message translates to:
  /// **'New password (optional, 8+ chars)'**
  String get newPwOpt;

  /// No description provided for @manageWho.
  ///
  /// In en, this message translates to:
  /// **'Choose admin to manage'**
  String get manageWho;

  /// No description provided for @allAdmins.
  ///
  /// In en, this message translates to:
  /// **'All admins'**
  String get allAdmins;

  /// No description provided for @assignAfterCreate.
  ///
  /// In en, this message translates to:
  /// **'Starts with no departments — assign them on this admin’s card below after creating.'**
  String get assignAfterCreate;

  /// No description provided for @selectDepts.
  ///
  /// In en, this message translates to:
  /// **'Select departments'**
  String get selectDepts;

  /// No description provided for @searchDepts.
  ///
  /// In en, this message translates to:
  /// **'Search departments…'**
  String get searchDepts;

  /// No description provided for @doneB.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get doneB;

  /// No description provided for @selectedN.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedN(int count);

  /// No description provided for @actionH.
  ///
  /// In en, this message translates to:
  /// **'ACTIONS'**
  String get actionH;

  /// No description provided for @manageCatsSub.
  ///
  /// In en, this message translates to:
  /// **'Organize how documents are classified.'**
  String get manageCatsSub;

  /// No description provided for @manageDeptsSub.
  ///
  /// In en, this message translates to:
  /// **'Departments that review incoming documents.'**
  String get manageDeptsSub;

  /// No description provided for @navThumbnails.
  ///
  /// In en, this message translates to:
  /// **'Page thumbnails'**
  String get navThumbnails;

  /// No description provided for @navOutline.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get navOutline;

  /// No description provided for @navSearch.
  ///
  /// In en, this message translates to:
  /// **'Search in document'**
  String get navSearch;

  /// No description provided for @navDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display options'**
  String get navDisplay;

  /// No description provided for @outlineTitle.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get outlineTitle;

  /// No description provided for @outlineEmpty.
  ///
  /// In en, this message translates to:
  /// **'This document has no outline.'**
  String get outlineEmpty;

  /// No description provided for @searchHintPdf.
  ///
  /// In en, this message translates to:
  /// **'Search text…'**
  String get searchHintPdf;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get searchNoResults;

  /// No description provided for @searchCount.
  ///
  /// In en, this message translates to:
  /// **'{current} / {count}'**
  String searchCount(int current, int count);

  /// No description provided for @searchNext.
  ///
  /// In en, this message translates to:
  /// **'Next match'**
  String get searchNext;

  /// No description provided for @searchPrev.
  ///
  /// In en, this message translates to:
  /// **'Previous match'**
  String get searchPrev;

  /// No description provided for @searchClose.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get searchClose;

  /// No description provided for @fitWidth.
  ///
  /// In en, this message translates to:
  /// **'Fit width'**
  String get fitWidth;

  /// No description provided for @fitPage.
  ///
  /// In en, this message translates to:
  /// **'Fit page'**
  String get fitPage;

  /// No description provided for @nightMode.
  ///
  /// In en, this message translates to:
  /// **'Night mode'**
  String get nightMode;

  /// No description provided for @nightModeNote.
  ///
  /// In en, this message translates to:
  /// **'Display only. The document is not changed.'**
  String get nightModeNote;

  /// No description provided for @pageOfN.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {total}'**
  String pageOfN(int page, int total);
  /// No description provided for @vpnTitle.
  ///
  /// In en, this message translates to:
  /// **'VPN access'**
  String get vpnTitle;

  /// No description provided for @vpnCanConnect.
  ///
  /// In en, this message translates to:
  /// **'Can connect'**
  String get vpnCanConnect;

  /// No description provided for @vpnCannotConnect.
  ///
  /// In en, this message translates to:
  /// **'Cannot connect'**
  String get vpnCannotConnect;

  /// No description provided for @vpnResetAccess.
  ///
  /// In en, this message translates to:
  /// **'Reset access'**
  String get vpnResetAccess;

  /// No description provided for @vpnTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get vpnTurnOff;

  /// No description provided for @vpnCloseB.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get vpnCloseB;

  /// No description provided for @vpnSetupCode.
  ///
  /// In en, this message translates to:
  /// **'For laptops: show setup code'**
  String get vpnSetupCode;

  /// No description provided for @vpnSetupCodeHelp.
  ///
  /// In en, this message translates to:
  /// **'Use this code with the WireGuard app on a laptop or another device.'**
  String get vpnSetupCodeHelp;

  /// No description provided for @vpnSetupCodeEmpty.
  ///
  /// In en, this message translates to:
  /// **'No setup code yet. Turn access on, or reset access, to create one.'**
  String get vpnSetupCodeEmpty;

  /// No description provided for @vpnActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get vpnActionFailed;

  /// No description provided for @vpnLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the latest status. Check the connection and try again.'**
  String get vpnLoadFailed;

  /// No description provided for @vpnMyTitle.
  ///
  /// In en, this message translates to:
  /// **'VPN'**
  String get vpnMyTitle;

  /// No description provided for @vpnMyHelp.
  ///
  /// In en, this message translates to:
  /// **'Connect to the office network securely from this device.'**
  String get vpnMyHelp;

  /// No description provided for @vpnConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get vpnConnected;

  /// No description provided for @vpnNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get vpnNotConnected;

  /// No description provided for @vpnConnectedHint.
  ///
  /// In en, this message translates to:
  /// **'This device can reach the office network.'**
  String get vpnConnectedHint;

  /// No description provided for @vpnConnectHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the switch to connect this device.'**
  String get vpnConnectHint;

  /// No description provided for @vpnWasReset.
  ///
  /// In en, this message translates to:
  /// **'Your access was reset by an admin. Tap the switch to set up this device again.'**
  String get vpnWasReset;

  /// No description provided for @vpnFirstTime.
  ///
  /// In en, this message translates to:
  /// **'The first tap sets this device up automatically. There are no codes to type.'**
  String get vpnFirstTime;

  /// No description provided for @vpnUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Automatic connection is not available on this device. Use the setup code below with the WireGuard app.'**
  String get vpnUnavailable;

  /// No description provided for @vpnShowMyCode.
  ///
  /// In en, this message translates to:
  /// **'Show my setup code'**
  String get vpnShowMyCode;

  /// No description provided for @vpnRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh status'**
  String get vpnRefresh;

  /// No description provided for @vpnTurnOffConfirm.
  ///
  /// In en, this message translates to:
  /// **'Turn off VPN access for {name}? They will no longer be able to connect.'**
  String vpnTurnOffConfirm(String name);

  /// No description provided for @vpnResetConfirm.
  ///
  /// In en, this message translates to:
  /// **'Reset VPN access for {name}? Their current setup will stop working and a new one will be created.'**
  String vpnResetConfirm(String name);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'my'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'my':
      return AppLocalizationsMy();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
