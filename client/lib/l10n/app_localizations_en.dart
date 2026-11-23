// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Secure Document Review';

  @override
  String get navHome => 'Home';

  @override
  String get navDocuments => 'Documents';

  @override
  String get navNew => 'New';

  @override
  String get navAlerts => 'Alerts';

  @override
  String get navInbox => 'Inbox';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navShare => 'Share';

  @override
  String get navUsers => 'Users';

  @override
  String get roleUploader => 'Uploader';

  @override
  String get roleAdmin => 'Admin — reviews assigned departments';

  @override
  String get roleSystem => 'System admin — accounts only';

  @override
  String get logoutT => 'Log out';

  @override
  String get securityT => 'Security';

  @override
  String get officialOnly => 'OFFICIAL USE ONLY';

  @override
  String get internalOnly => 'Secure Document Review · internal use only';

  @override
  String get brandDocs => 'DOCS';

  @override
  String get brandSecureInternal => 'SECURE · INTERNAL';

  @override
  String get clearSearchT => 'Clear search';

  @override
  String get cancelB => 'Cancel';

  @override
  String get saveB => 'Save';

  @override
  String get backB => 'Back';

  @override
  String get retryB => 'Try again';

  @override
  String get loadFailT => 'Something didn’t load';

  @override
  String get deleteB => 'Delete';

  @override
  String get welcome => 'Welcome back';

  @override
  String get signinSub => 'Sign in to continue your work.';

  @override
  String get emailL => 'Email';

  @override
  String get emailHint => 'e.g. admin@sdr.local';

  @override
  String get passL => 'Password';

  @override
  String get passHint => 'Enter your password';

  @override
  String get signin => 'Sign in';

  @override
  String get forgotQ => 'Forgot password?';

  @override
  String get demoBox => 'TRY A DEMO ACCOUNT';

  @override
  String get demoAdmin => 'Admin demo';

  @override
  String get demoUploader => 'Uploader demo';

  @override
  String get brandHead => 'Secure Document Review';

  @override
  String get brandSub =>
      'The official channel for submitting, reviewing, and returning government documents — every step tracked.';

  @override
  String get trust1 => 'Role-based access · full audit trail';

  @override
  String get trust2 => 'Annotations flattened into the official PDF';

  @override
  String get trust3 => 'Screenshot protection on sensitive screens';

  @override
  String get compactTag => 'Government Document Management System';

  @override
  String get enterBoth => 'Please enter your email and password.';

  @override
  String get noServer =>
      'Cannot reach the server. Please check your connection and try again.';

  @override
  String get otpTitle => 'Check your phone';

  @override
  String get otpSub =>
      'Enter the 6-digit code sent by SMS. It expires in 10 minutes.';

  @override
  String get verifyBtn => 'Verify & sign in';

  @override
  String get backResend => 'Back to sign in (resends a fresh code)';

  @override
  String get code6err => 'Enter the 6-digit code.';

  @override
  String get sessionExpired => 'Session expired. Please sign in again.';

  @override
  String get forgotTitle => 'Reset password';

  @override
  String get forgotSub1 => 'We’ll email you a 6-digit reset code.';

  @override
  String get forgotSub2 =>
      'Enter the code from your email plus a new password.';

  @override
  String get acctEmail => 'Account email';

  @override
  String get sendCodeBtn => 'Send code';

  @override
  String get resetBtn => 'Reset password';

  @override
  String get backSignin => 'Back to sign in';

  @override
  String get emailRequired => 'Enter your account email.';

  @override
  String get resetDone => 'Password reset. Please sign in.';

  @override
  String get secTitle => 'Security';

  @override
  String get secSub => 'Password and two-factor sign-in.';

  @override
  String get changePw => 'Change password';

  @override
  String get curPw => 'Current password';

  @override
  String get newPw => 'New password (8+ chars)';

  @override
  String get confirmPw => 'Confirm new password';

  @override
  String get pwChanged => 'Password changed.';

  @override
  String get pwShort => 'New password must be at least 8 characters.';

  @override
  String get pwMismatch => 'Passwords do not match.';

  @override
  String get smsTitle => 'SMS two-factor';

  @override
  String get onB => 'ON';

  @override
  String get offB => 'OFF';

  @override
  String onDesc(String phone) {
    return 'Signing in asks for an SMS code sent to $phone.';
  }

  @override
  String get onDescNoPhone => 'Signing in asks for an SMS code.';

  @override
  String get offDesc => 'Add an SMS code step after your password.';

  @override
  String get phoneHint => 'Phone (+959…)';

  @override
  String get phoneBad => 'Enter your phone number in +959… format.';

  @override
  String get codeSent => 'Code sent by SMS. Enter it below.';

  @override
  String get codeHint => '6-digit code';

  @override
  String get confirmEnable => 'Confirm & enable';

  @override
  String get turnOff => 'Turn off 2FA';

  @override
  String get disableHint => 'Confirm with your password';

  @override
  String get enabledOk => 'Two-factor authentication is on.';

  @override
  String get disabledOk => 'Two-factor authentication is off.';

  @override
  String get greetMorning => 'Good morning';

  @override
  String get greetAfternoon => 'Good afternoon';

  @override
  String get greetEvening => 'Good evening';

  @override
  String get todaySub => 'here is where your documents stand.';

  @override
  String get draftsCard => 'Drafts to finish';

  @override
  String get reviewerCard => 'With the reviewer';

  @override
  String get reviewedCard => 'Reviewed & returned';

  @override
  String get recentDocs => 'Recent documents';

  @override
  String get viewAll => 'View all';

  @override
  String get noDocs => 'No documents yet';

  @override
  String get noDocsSub => 'Upload your first PDF and it will appear here.';

  @override
  String get uploadDoc => 'Upload a document';

  @override
  String get uploadCta => 'Upload a new document';

  @override
  String get uploadCtaSub => 'PDF up to 50 MB — takes about a minute';

  @override
  String unreadN(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 's',
      one: '',
    );
    return 'You have $countString unread notification$_temp0.';
  }

  @override
  String get reviewsFirst => 'Reviews and returns show up here first.';

  @override
  String get openB => 'Open';

  @override
  String get inboxT => 'Inbox';

  @override
  String docsWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count documents waiting.',
      one: '1 document waiting.',
      zero: 'Documents waiting for review appear here.',
    );
    return '$_temp0';
  }

  @override
  String get caughtUp => 'All caught up';

  @override
  String get noMatch =>
      'Nothing matches these filters. New submissions will land here.';

  @override
  String get needAction => 'Needs action';

  @override
  String get archive => 'Archive';

  @override
  String get allCats => 'All';

  @override
  String get allDepts => 'All departments';

  @override
  String get markAll => 'Mark all read';

  @override
  String get searchDocs => 'Search ID, title, department…';

  @override
  String get idH => 'ID';

  @override
  String get summaryH => 'SUMMARY';

  @override
  String get deptH => 'DEPARTMENT';

  @override
  String get stateH => 'STATE';

  @override
  String get submittedH => 'SUBMITTED';

  @override
  String get noIssues => 'No issues match. New submissions land here.';

  @override
  String get reviewB => 'Review';

  @override
  String get viewB => 'View';

  @override
  String get trashAskT => 'Move to trash?';

  @override
  String trashAskM(String title) {
    return '“$title” will be removed from the inbox and moved to Trash. It can be restored from the Documents page.';
  }

  @override
  String get trashB => 'Move to trash';

  @override
  String get openArrow => 'Open →';

  @override
  String get usersT => 'Users & Access';

  @override
  String get accountsSub => 'Accounts and department assignments.';

  @override
  String accountsN(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 's',
      one: '',
    );
    return '$count account$_temp0.';
  }

  @override
  String get createAcc => 'Create account';

  @override
  String get fullName => 'Full name';

  @override
  String get tempPw => 'Temporary password (8+ chars)';

  @override
  String get roleUp => 'Uploader — sends to their admin';

  @override
  String get homeDept => 'Home department';

  @override
  String get managesDepts => 'Manages departments';

  @override
  String get createdOk => 'Account created.';

  @override
  String get assignT => 'DEPARTMENT ASSIGNMENTS';

  @override
  String get assignSub =>
      'Saving replaces the admin’s set at once — removed departments become inaccessible immediately.';

  @override
  String get savingB => 'Saving…';

  @override
  String get noAdmins => 'No admin accounts yet.';

  @override
  String get allAccs => 'ALL ACCOUNTS';

  @override
  String get noDepts => 'No departments';

  @override
  String get noDept => 'No department';

  @override
  String get activateB => 'Activate';

  @override
  String get deactivateB => 'Deactivate';

  @override
  String activatedM(String name) {
    return '$name activated.';
  }

  @override
  String deactivatedM(String name) {
    return '$name deactivated.';
  }

  @override
  String assignedOk(String name) {
    return 'Departments updated for $name.';
  }

  @override
  String get pickHome => 'Pick a home department for the uploader.';

  @override
  String get credsRequired =>
      'Name, valid email and 8+ char password required.';

  @override
  String get shareT => 'Share with departments';

  @override
  String get shareSub =>
      'FYI broadcast to your departments — read-only, skips the review queue.';

  @override
  String get titleL => 'Title';

  @override
  String get titleHint => 'What is this about?';

  @override
  String get catL => 'Category';

  @override
  String get deptsL => 'Departments';

  @override
  String get selectAll => 'Select all';

  @override
  String get clearAllB => 'Clear all';

  @override
  String get pdfL => 'PDF file';

  @override
  String get pdfPick => 'Choose PDF file… (up to 50 MB)';

  @override
  String get shareB => 'Share';

  @override
  String shareN(int count) {
    return 'Share with $count.';
  }

  @override
  String get backInbox => 'Back to inbox';

  @override
  String get sharedOk => 'Shared with the selected departments.';

  @override
  String get errTitle => 'Title is required.';

  @override
  String get errCat => 'Pick a category.';

  @override
  String get errDepts => 'Tick at least one department.';

  @override
  String get errPdf => 'Attach a PDF file.';

  @override
  String get errBig => 'PDF exceeds 50 MB limit';

  @override
  String get errHeader => 'Invalid PDF file header';

  @override
  String get myDocs => 'My Documents';

  @override
  String get allDocs => 'All Documents';

  @override
  String get docsSub => 'Find, open, and track every document.';

  @override
  String get newB => 'New';

  @override
  String get tabDrafts => 'Drafts';

  @override
  String get tabSubmitted => 'Submitted';

  @override
  String get tabReview => 'Under review';

  @override
  String get tabReviewed => 'Reviewed';

  @override
  String get tabTrash => 'Trash';

  @override
  String get searchHint => 'Search title or document number…';

  @override
  String get catF => 'Category';

  @override
  String get deptF => 'Department';

  @override
  String get resetF => 'Reset filters';

  @override
  String foundN(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 's',
      one: '',
    );
    return '$count document$_temp0 found';
  }

  @override
  String get trashEmptyT => 'Trash is empty';

  @override
  String get trashEmptyS => 'Deleted documents will appear here.';

  @override
  String get noneFoundT => 'No documents found';

  @override
  String get noneFoundS => 'Try a different search or clear the filters.';

  @override
  String get clearF => 'Clear filters';

  @override
  String get inTrashV => 'In trash';

  @override
  String get restoreB => 'Restore';

  @override
  String get restoreT => 'Restore document?';

  @override
  String restoreM(String title) {
    return '“$title” will be moved back to your documents with its previous status.';
  }

  @override
  String get deleteT => 'Delete permanently?';

  @override
  String deleteM(String title) {
    return '“$title” and all of its files will be destroyed. This cannot be undone.';
  }

  @override
  String get deleteForever => 'Delete forever';

  @override
  String get titleH => 'TITLE';

  @override
  String get updatedH => 'UPDATED';

  @override
  String get newDocT => 'New Document';

  @override
  String get newDocS => 'Fill in the details and attach your PDF.';

  @override
  String get docTitleL => 'Document Title';

  @override
  String get docTitleHint => 'Enter document title';

  @override
  String goesTo(String dept) {
    return 'Goes to $dept — your admin reviews it there.';
  }

  @override
  String get goesToUnknown =>
      'Goes to your department — your admin reviews it there.';

  @override
  String get saveDraftB => 'Save Draft';

  @override
  String get savedDraftM => 'Document saved as draft';

  @override
  String get titleReq => 'Document Title is required';

  @override
  String get catReq => 'Please select a category';

  @override
  String get pdfReq => 'Please attach a PDF file';

  @override
  String get pdfBig => 'PDF exceeds 50 MB';

  @override
  String get pdfBad => 'Invalid PDF';

  @override
  String get editDraftT => 'Edit draft';

  @override
  String get replacePdf => 'Replace PDF';

  @override
  String get optionalT => '(optional)';

  @override
  String currentFile(String name) {
    return 'Current file: $name';
  }

  @override
  String get changesSavedM => 'Changes saved';

  @override
  String get titleRequired => 'Document title is required';

  @override
  String get detailDept => 'DEPARTMENT';

  @override
  String get noVersions => 'No versions recorded.';

  @override
  String get viewOriginal => 'View Original PDF';

  @override
  String get viewReviewed => 'View Reviewed PDF';

  @override
  String get submitReview => 'Submit for Review';

  @override
  String get submittedReview => 'Submitted for review';

  @override
  String get uploadNewVersion => 'Upload New Version';

  @override
  String get newVersionDone => 'New version uploaded';

  @override
  String get saveChangesB => 'Save changes';

  @override
  String get annotateFirst => 'Draw at least one annotation before saving';

  @override
  String get reviewSaved => 'Review saved — PDF will be flattened server-side';

  @override
  String get loadingDoc => 'Loading document…';

  @override
  String get noDoc => 'No document loaded';

  @override
  String get notifT => 'Notifications';

  @override
  String get notifSub => 'Reviews, returns, and updates.';

  @override
  String get markAllReadB => 'Mark all read';

  @override
  String get noNotifT => 'No notifications';

  @override
  String get noNotifSub =>
      'You’re all caught up. New activity will appear here.';

  @override
  String get manageDeptsT => 'Manage Departments';

  @override
  String get addDept => 'Add department';

  @override
  String get nameL => 'Name';

  @override
  String get codeL => 'Code';

  @override
  String get orderL => 'Order';

  @override
  String get addB => 'Add';

  @override
  String get editB => 'Edit';

  @override
  String get activeT => 'Active';

  @override
  String get inactiveT => 'Inactive';

  @override
  String get editDeptT => 'Edit department';

  @override
  String get deleteDeptT => 'Delete department?';

  @override
  String deleteDeptM(String name) {
    return '“$name” will be permanently removed. Departments used by documents or users cannot be deleted — deactivate them instead.';
  }

  @override
  String get createdM => 'Department created successfully.';

  @override
  String get updatedM => 'Department updated successfully.';

  @override
  String get deletedM => 'Department deleted.';

  @override
  String get noDeptsFound => 'No departments found.';

  @override
  String get manageCatsT => 'Manage Categories';

  @override
  String get addCat => 'Add category';

  @override
  String get editCatT => 'Edit category';

  @override
  String get deleteCatT => 'Delete category?';

  @override
  String deleteCatM(String name) {
    return '“$name” will be permanently removed.';
  }

  @override
  String get noCatsFound => 'No categories found.';

  @override
  String get adminDashT => 'Dashboard';

  @override
  String get needsActionC => 'Needs action';

  @override
  String get archiveC => 'Archive';

  @override
  String get totalDocs => 'Total documents';

  @override
  String get openInbox => 'Open Inbox';

  @override
  String get sessionTimeout => 'Session timed out (15m idle)';

  @override
  String get blockedDev =>
      'This device is not allowed (root/jailbreak detected).';

  @override
  String get langName => 'English';

  @override
  String get switchLang => 'Switch to Burmese';

  @override
  String get stateDraft => 'Draft';

  @override
  String get stateSubmitted => 'Submitted';

  @override
  String get stateReview => 'Under review';

  @override
  String get stateReviewed => 'Reviewed';

  @override
  String get stateTrash => 'Trash';

  @override
  String get newTag => 'NEW';

  @override
  String pageOf(int page, int last, int total) {
    return 'Page $page of $last · $total total';
  }

  @override
  String get prevB => '← Prev';

  @override
  String get nextB => 'Next →';

  @override
  String markAllReadN(int count) {
    return 'Mark all read ($count)';
  }

  @override
  String needActionN(int count) {
    return 'Needs action ($count)';
  }

  @override
  String archiveN(int count) {
    return 'Archive ($count)';
  }

  @override
  String allCatsN(int count) {
    return 'All categories ($count)';
  }

  @override
  String allDeptsN(int count) {
    return 'All departments ($count)';
  }

  @override
  String get uploadB => 'Upload';

  @override
  String get catT => 'Categories';

  @override
  String get deptT => 'Departments';

  @override
  String get metaCategory => 'CATEGORY';

  @override
  String get metaUploader => 'UPLOADER';

  @override
  String get metaVersion => 'VERSION';

  @override
  String get versionHistory => 'Version History';

  @override
  String get vhVersion => 'Version';

  @override
  String get vhFile => 'Filename';

  @override
  String get vhSize => 'Size';

  @override
  String get vhUploaded => 'Uploaded';

  @override
  String get vhStatus => 'Status';

  @override
  String get choosePdf => 'Choose PDF file…';

  @override
  String get docNotFound => 'Document not found';

  @override
  String trashDetailM(String title) {
    return '“$title” will be moved to the Trash tab. It can be restored later.';
  }

  @override
  String get catCreatedM => 'Category created successfully.';

  @override
  String get catUpdatedM => 'Category updated successfully.';

  @override
  String get catDeletedM => 'Category deleted.';

  @override
  String get dashTitle => 'Administrator Dashboard';

  @override
  String get dashSub => 'System overview and quick actions.';

  @override
  String get statTotal => 'Total documents';

  @override
  String get statPending => 'Pending review';

  @override
  String get statReviewed => 'Reviewed';

  @override
  String get statUnread => 'Unread alerts';

  @override
  String get viewReadOnly => 'Read only';

  @override
  String get viewReviewedRO => 'Reviewed — read only';

  @override
  String get unsavedNotes => 'Unsaved annotations';

  @override
  String get saveReviewB => 'Save Review';

  @override
  String get reviewedPdfB => 'Reviewed PDF';

  @override
  String get pdfB => 'PDF';

  @override
  String get prevPageT => 'Previous page';

  @override
  String get nextPageT => 'Next page';

  @override
  String get toolPan => 'Pan / scroll';

  @override
  String get toolPen => 'Pen — tap again for colors';

  @override
  String get toolHigh => 'Highlighter — tap again for colors';

  @override
  String get toolLine => 'Straight line — tap again for colors';

  @override
  String get toolRect => 'Rectangle — tap again for colors';

  @override
  String get toolText => 'Text note — tap a page to place it';

  @override
  String get toolAnnotate => 'Annotate';

  @override
  String get toolDoneAnnotating => 'Done annotating';

  @override
  String get textNoteTitle => 'Add text note';

  @override
  String get textNoteHint => 'Type the note';

  @override
  String get toolEraser => 'Eraser';

  @override
  String get toolUndo => 'Undo';

  @override
  String get toolRedo => 'Redo';

  @override
  String get zoomOutT => 'Zoom out';

  @override
  String get zoomInT => 'Zoom in';

  @override
  String get markReadB => 'Mark read';

  @override
  String get addDeptH => 'ADD DEPARTMENT';

  @override
  String get addCatH => 'ADD CATEGORY';

  @override
  String get resetZoomT => 'Reset zoom to 100%';

  @override
  String get fullscrT => 'Fullscreen';

  @override
  String get exitFullscrT => 'Exit fullscreen';

  @override
  String get colorHdr => 'COLOR';

  @override
  String get widthHdr => 'WIDTH';

  @override
  String get strokeHdr => 'STROKE SIZE';

  @override
  String get colorRed => 'Red';

  @override
  String get colorBlack => 'Black';

  @override
  String get colorBlue => 'Blue';

  @override
  String get colorGreen => 'Green';

  @override
  String get colorYellow => 'Yellow';

  @override
  String get takeoverT => 'Move departments?';

  @override
  String takeoverM(String name) {
    return 'These are held by other admins. Moving reassigns them to $name in one go:';
  }

  @override
  String get takeoverB => 'Move them';

  @override
  String heldBy(String name) {
    return 'held by $name';
  }

  @override
  String get editAccT => 'Edit account';

  @override
  String get phoneOpt => 'Phone (optional, +959…)';

  @override
  String get newPwOpt => 'New password (optional, 8+ chars)';

  @override
  String get manageWho => 'Choose admin to manage';

  @override
  String get allAdmins => 'All admins';

  @override
  String get assignAfterCreate =>
      'Starts with no departments — assign them on this admin’s card below after creating.';

  @override
  String get selectDepts => 'Select departments';

  @override
  String get searchDepts => 'Search departments…';

  @override
  String get doneB => 'Done';

  @override
  String selectedN(int count) {
    return '$count selected';
  }

  @override
  String get actionH => 'ACTIONS';

  @override
  String get manageCatsSub => 'Organize how documents are classified.';

  @override
  String get manageDeptsSub => 'Departments that review incoming documents.';

  @override
  String get navThumbnails => 'Page thumbnails';

  @override
  String get navOutline => 'Outline';

  @override
  String get navSearch => 'Search in document';

  @override
  String get navDisplay => 'Display options';

  @override
  String get outlineTitle => 'Outline';

  @override
  String get outlineEmpty => 'This document has no outline.';

  @override
  String get searchHintPdf => 'Search text…';

  @override
  String get searchNoResults => 'No matches';

  @override
  String searchCount(int current, int count) {
    return '$current / $count';
  }

  @override
  String get searchNext => 'Next match';

  @override
  String get searchPrev => 'Previous match';

  @override
  String get searchClose => 'Close search';

  @override
  String get fitWidth => 'Fit width';

  @override
  String get fitPage => 'Fit page';

  @override
  String get nightMode => 'Night mode';

  @override
  String get nightModeNote => 'Display only. The document is not changed.';

  @override
  String pageOfN(int page, int total) {
    return 'Page $page of $total';
  }
  @override
  String get vpnTitle => 'VPN access';

  @override
  String get vpnCanConnect => 'Can connect';

  @override
  String get vpnCannotConnect => 'Cannot connect';

  @override
  String get vpnResetAccess => 'Reset access';

  @override
  String get vpnTurnOff => 'Turn off';

  @override
  String get vpnCloseB => 'Close';

  @override
  String get vpnSetupCode => 'For laptops: show setup code';

  @override
  String get vpnSetupCodeHelp => 'Use this code with the WireGuard app on a laptop or another device.';

  @override
  String get vpnSetupCodeEmpty => 'No setup code yet. Turn access on, or reset access, to create one.';

  @override
  String get vpnActionFailed => 'Something went wrong. Please try again.';

  @override
  String get vpnLoadFailed => 'Could not load the latest status. Check the connection and try again.';

  @override
  String get vpnMyTitle => 'VPN';

  @override
  String get vpnMyHelp => 'Connect to the office network securely from this device.';

  @override
  String get vpnConnected => 'Connected';

  @override
  String get vpnNotConnected => 'Not connected';

  @override
  String get vpnConnectedHint => 'This device can reach the office network.';

  @override
  String get vpnConnectHint => 'Tap the switch to connect this device.';

  @override
  String get vpnWasReset => 'Your access was reset by an admin. Tap the switch to set up this device again.';

  @override
  String get vpnFirstTime => 'The first tap sets this device up automatically. There are no codes to type.';

  @override
  String get vpnUnavailable => 'Automatic connection is not available on this device. Use the setup code below with the WireGuard app.';

  @override
  String get vpnShowMyCode => 'Show my setup code';

  @override
  String get vpnRefresh => 'Refresh status';

  @override
  String vpnTurnOffConfirm(String name) {
    return 'Turn off VPN access for $name? They will no longer be able to connect.';
  }

  @override
  String vpnResetConfirm(String name) {
    return 'Reset VPN access for $name? Their current setup will stop working and a new one will be created.';
  }
}
