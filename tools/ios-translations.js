// The iPhone app's Malayalam. The left side is the English text exactly as
// the Swift code has it in tr("…"); "|context" tells apart one English word
// that is translated two ways.
//
// After any change here or in src/translations.js, run:
//   node tools/generate-swift-translations.js

/// Same meaning as something the web app says: its wording is reused, named
/// by its key in src/translations.js (or built from it).
export const FROM_WEB = {
  // Tabs and counter
  'MTC Counter': 'appTitle',
  'Counter': 'counterTab',
  'Offertory': 'offertoryTitle',
  'History': 'historyTab',
  'Statistics': 'statsTab',
  'Male': 'male',
  'Female': 'female',
  'Total': 'total',
  'GRAND TOTAL': 'grandTotal',
  'Tap anywhere to add +1': 'tapHint',
  'Rounds': 'roundTitle',
  'Round {n}': 'roundN',
  'Remove round {n}': 'roundRemoveLabel',
  'Add Round': 'addRoundBtn',
  'Clear': 'offertorySignClear',
  'Save': 'saveBtn',
  'Save Record': 'saveBtn',
  'Lock': 'lockOff',
  'Locked': 'lockOn',
  'Only the counters and rounds respond now. Tap Locked to unlock.': ml => ml.lockOnToast.replace('🔒 ', ''),

  // Service details
  'SERVICE DETAILS': 'detailsTitle',
  'Service Details': 'detailsTitle',
  'Service details': 'detailsTitle',
  'Tap to add parish, celebrant and sermon': 'detailsEmpty',
  'Date': 'dateLabel',
  'Service': 'service',
  'Parish': 'parish',
  'Celebrant': 'celebrant',
  'Co-Celebrants': 'coCelebrantsLabel',
  'Co-celebrant names (comma-separated)': 'coCelebrantsPlaceholder',
  'Sermon': 'sermon',
  'Sermon Title': 'sermonLabel',
  'Scripture': 'scripture',
  'Select Book': 'selectBook',
  'Weekly theme': 'weeklyTheme',
  'Gospel': 'lectionaryGospel',
  "The {year} lectionary hasn't been added yet — sermon themes won't fill in automatically.": 'lectionaryMissing',
  'Manage Celebrants': 'manageCelebrants',
  'Manage Parishes': 'manageParishes',
  'Add': 'addCelebrant',

  // Offertory
  'Currency': 'offertoryCurrency',
  'Venue': 'offertoryVenue',
  'Venue (e.g. Hall of Peace)': ml => `${ml.offertoryVenue} (${ml.offertoryVenuePlaceholder})`,
  'Birthday': 'offertoryBirthday',
  'Wedding': 'offertoryWedding',
  'Special': 'offertorySpecial',
  'Family Day': 'offertoryFamilyDay',
  'Upakoshanam': 'offertoryUpakoshanam',
  'Total|offertory': 'offertoryTotal',
  'Note / coin': ml => ml.offertoryDenomination.replace('/', '/\n'), // two lines: the column is narrow
  'Unit': 'offertoryUnit',
  'Amount in words': 'offertoryInWords',
  'Signatures': 'offertorySignatures',
  'Signature': ml => ml.offertorySignature1.replace(' (1)', ''),
  'Black': 'offertoryInkBlack',
  'Blue': 'offertoryInkBlue',
  'Dark blue': 'offertoryInkNavy',
  'Sign here': 'offertorySignHere',
  'Name (optional)': 'offertorySignName',
  'Signed. Clear the signatures to change the counts.': 'offertorySignedNote',
  'Signatures done. The offertory can no longer be changed.': 'offertoryLockedNote',
  'Start a new sheet': 'offertoryNewSheet',
  'Count the offertory first, then sign.': 'offertorySignCountFirst',
  'Offertory PDF': 'offertoryPdf',

  // History, statistics and settings
  'No records yet': 'noRecords',
  'Share': 'statsShare',
  'Total Services': 'totalServices',
  'Month': 'statsPeriodMonth',
  'Year': 'statsPeriodYear',
  'All time': 'statsPeriodAll',
  'All parishes': 'statsAllParishes',
  'No records in this period.': 'statsNoRecordsPeriod',
  'No offertory recorded in this period.': 'statsOffertoryNone',
  'Offertory statistics': 'statsOffertoryTitle',
  'Total offertory': 'statsOffertoryTotal',
  'Services with offertory': 'statsOffertoryServices',
  'Average per service': 'statsAveragePerService',
  'Highest': 'highestService',
  'Lowest': 'lowestService',
  'Backup': 'backupBtn',
  'Data Management': 'dataManagement',
};

/// No equivalent in the web app: translated for the iPhone app.
export const IPHONE_ONLY = {
  // Counter
  'MarThoma Church Attendance': 'മാർത്തോമ്മാ പള്ളി ഹാജർ',
  '{n} round(s)': '{n} റൗണ്ട്',
  '{male}M  {female}F  = {total}': 'പു {male}  സ്ത്രീ {female}  = {total}',
  'Save this service?': 'ഈ ശുശ്രൂഷ സേവ് ചെയ്യണോ?',
  'Edit service details': 'ശുശ്രൂഷ വിവരങ്ങൾ തിരുത്തുക',
  'Saved': 'സേവ് ചെയ്തു',
  'Cancel': 'റദ്ദാക്കുക',
  'OK': 'ശരി',
  'Done': 'പൂർത്തിയായി',

  // Counter: read aloud by VoiceOver
  'Opens the service details': 'ശുശ്രൂഷ വിവരങ്ങൾ തുറക്കും',
  'Counting locked': 'എണ്ണൽ ലോക്ക് ചെയ്തു',
  'Lock counting': 'എണ്ണൽ ലോക്ക് ചെയ്യുക',
  'Unlocks the rest of the app': 'ആപ്പിന്റെ ബാക്കി ഭാഗങ്ങൾ അൺലോക്ക് ചെയ്യും',
  'Only the counters and rounds will respond': 'കൗണ്ടറുകളും റൗണ്ടുകളും മാത്രം പ്രവർത്തിക്കും',
  'Subtract one {label}': '{label}: ഒന്ന് കുറയ്ക്കുക',
  'Tap to add one': 'ഒന്ന് ചേർക്കാൻ ടാപ്പ് ചെയ്യുക',

  // Offertory sent from the Apple Watch
  'Offertory from Apple Watch': 'Apple Watch-ൽ നിന്നുള്ള സ്തോത്രകാഴ്ച',
  'Use it': 'ഉപയോഗിക്കുക',
  'Ignore': 'അവഗണിക്കുക',
  'Counted on the watch: {amount}.': 'വാച്ചിൽ എണ്ണിയത്: {amount}.',
  'Signed on the watch.': 'വാച്ചിൽ ഒപ്പിട്ടു.',
  "This phone's sheet is signed, so it can't be changed. Clear its signatures, then send again from the watch.":
    'ഈ ഫോണിലെ ഷീറ്റിൽ ഒപ്പിട്ടതിനാൽ അത് മാറ്റാനാവില്ല. ഒപ്പുകൾ മായ്ച്ച ശേഷം വാച്ചിൽ നിന്ന് വീണ്ടും അയയ്ക്കുക.',
  "The signatures on this phone's sheet are done, so it can't be changed. Save the record or start a new sheet, then send again from the watch.":
    'ഈ ഫോണിലെ ഷീറ്റിൽ ഒപ്പുകൾ പൂർത്തിയായതിനാൽ അത് മാറ്റാനാവില്ല. റെക്കോർഡ് സേവ് ചെയ്യുകയോ പുതിയ ഷീറ്റ് തുടങ്ങുകയോ ചെയ്ത ശേഷം വാച്ചിൽ നിന്ന് വീണ്ടും അയയ്ക്കുക.',
  "Use it to fill this phone's Offertory sheet.": 'ഈ ഫോണിലെ സ്തോത്രകാഴ്ച ഷീറ്റ് പൂരിപ്പിക്കാൻ ഇത് ഉപയോഗിക്കുക.',
  "Using it replaces the counts on this phone's Offertory sheet.":
    'ഇത് ഉപയോഗിച്ചാൽ ഈ ഫോണിലെ സ്തോത്രകാഴ്ച ഷീറ്റിലെ എണ്ണം മാറ്റിസ്ഥാപിക്കും.',

  // Service details
  'Service (optional) — e.g. Morning, Evening': 'ശുശ്രൂഷ (ഓപ്ഷണൽ) — ഉദാ. രാവിലെ, വൈകുന്നേരം',
  'Manage': 'നിയന്ത്രിക്കുക',
  'None': 'ഒന്നുമില്ല',
  'Select Co-Celebrants': 'സഹ-കാര്യസ്ഥന്മാരെ തിരഞ്ഞെടുക്കുക',
  'Sermon & Scripture': 'പ്രഭാഷണവും തിരുവെഴുത്തും',
  'Use as the sermon title and reading': 'പ്രഭാഷണ ശീർഷകമായും വായനയായും ഉപയോഗിക്കുക',
  'Book': 'പുസ്തകം',
  'Chapter': 'അദ്ധ്യായം',
  'From verse': 'വാക്യം മുതൽ',
  'To verse': 'വാക്യം വരെ',
  'Reference': 'റഫറൻസ്',
  'Notes': 'കുറിപ്പുകൾ',
  'These details are kept as you type. They are saved with the count and the offertory when you tap Save Record on the Counter tab.':
    'ടൈപ്പ് ചെയ്യുമ്പോൾത്തന്നെ ഈ വിവരങ്ങൾ സൂക്ഷിക്കപ്പെടും. കൗണ്ടർ ടാബിൽ "സേവ്" ടാപ്പ് ചെയ്യുമ്പോൾ എണ്ണത്തിനും സ്തോത്രകാഴ്ചയ്ക്കും ഒപ്പം ഇവ സേവ് ചെയ്യും.',
  'Add new…': 'പുതിയത് ചേർക്കുക…',
  'Saved|list': 'സംരക്ഷിച്ചവ',

  // Offertory
  'Sheet': 'ഷീറ്റ്',
  'Special column name (e.g. Harvest Festival)': 'പ്രത്യേക കോളത്തിന്റെ പേര് (ഉദാ. Harvest Festival)',
  'The date and church name on the sheet come from Service details on the Counter tab.':
    'ഷീറ്റിലെ തീയതിയും പള്ളിയുടെ പേരും കൗണ്ടർ ടാബിലെ ശുശ്രൂഷ വിവരങ്ങളിൽ നിന്നാണ് എടുക്കുന്നത്.',
  'Totals': 'ആകെത്തുകകൾ',
  '{note} units': '{note}: എണ്ണം',
  '{ink} pen': '{ink} പേന',
  'Signature box': 'ഒപ്പിടാനുള്ള കളം',
  'Sign with a finger. The first signature locks the counts. After both, they can no longer be changed.':
    'വിരൽ കൊണ്ട് ഒപ്പിടുക. ആദ്യ ഒപ്പോടെ എണ്ണം ലോക്ക് ആകും. രണ്ട് ഒപ്പും ആയാൽ എണ്ണം ഇനി മാറ്റാനാവില്ല.',
  'Start a new sheet?': 'പുതിയ ഷീറ്റ് തുടങ്ങണോ?',
  "The signed sheet's counts and signatures will be removed. To keep them, save the record first.":
    'ഒപ്പിട്ട ഷീറ്റിലെ എണ്ണവും ഒപ്പുകളും നീക്കം ചെയ്യും. അവ സൂക്ഷിക്കാൻ ആദ്യം റെക്കോർഡ് സേവ് ചെയ്യുക.',
  'The sheet is saved with the service when you save the record on the Counter tab.':
    'കൗണ്ടർ ടാബിൽ റെക്കോർഡ് സേവ് ചെയ്യുമ്പോൾ ഷീറ്റും ശുശ്രൂഷയോടൊപ്പം സേവ് ചെയ്യും.',
  'Change currency?': 'കറൻസി മാറ്റണോ?',
  'Change and drop those counts': 'മാറ്റുക, ആ എണ്ണം നീക്കം ചെയ്യുക',
  "Some notes or coins you counted don't exist in the new currency. Their counts will be removed.":
    'നിങ്ങൾ എണ്ണിയ ചില നോട്ടുകളോ നാണയങ്ങളോ പുതിയ കറൻസിയിൽ ഇല്ല. അവയുടെ എണ്ണം നീക്കം ചെയ്യും.',

  // History
  'Search by date, celebrant, parish…': 'തീയതി, കാര്യസ്ഥൻ, ഇടവക…',
  'Select a record': 'ഒരു റെക്കോർഡ് തിരഞ്ഞെടുക്കുക',
  'Choose a record from the sidebar to view details.': 'വിവരങ്ങൾ കാണാൻ വശത്തെ പട്ടികയിൽ നിന്ന് ഒരു റെക്കോർഡ് തിരഞ്ഞെടുക്കുക.',
  'Save your first attendance record from the Counter tab.': 'കൗണ്ടർ ടാബിൽ നിന്ന് നിങ്ങളുടെ ആദ്യ ഹാജർ റെക്കോർഡ് സേവ് ചെയ്യുക.',
  'Attendance': 'ഹാജർ',
  'Signed': 'ഒപ്പിട്ടു',
  'Share to WhatsApp': 'WhatsApp-ൽ പങ്കിടുക',
  'Share as Text': 'ടെക്സ്റ്റ് ആയി പങ്കിടുക',
  'MTC Attendance': 'എം.ടി.സി ഹാജർ',

  // Settings
  'Settings': 'ക്രമീകരണങ്ങൾ',
  'Language': 'ഭാഷ',
  'Total Attendees': 'ആകെ പങ്കെടുത്തവർ',
  'Average Attendance': 'ശരാശരി ഹാജർ',
  'Total Male': 'ആകെ പുരുഷൻ',
  'Total Female': 'ആകെ സ്ത്രീ',
  'Highest Service': 'ഏറ്റവും ഉയർന്ന ശുശ്രൂഷ',
  'Lowest Service': 'ഏറ്റവും കുറഞ്ഞ ശുശ്രൂഷ',
  '{n} on {date}': '{n} ({date})',
  'No saved services yet.': 'ഇതുവരെ സേവ് ചെയ്ത ശുശ്രൂഷകളില്ല.',
  'Average vs {period}': 'ശരാശരി ({period} മായി താരതമ്യം)',

  // Settings, statistics: read aloud by VoiceOver
  'Period': 'കാലയളവ്',
  'Previous month': 'കഴിഞ്ഞ മാസം',
  'Previous year': 'കഴിഞ്ഞ വർഷം',
  'Next month': 'അടുത്ത മാസം',
  'Next year': 'അടുത്ത വർഷം',
  'Up {n} percent': '{n} ശതമാനം കൂടുതൽ',
  'Down {n} percent': '{n} ശതമാനം കുറവ്',
  'No change': 'മാറ്റമില്ല',

  // Settings, continued
  'Amounts in different currencies are never added together.': 'വ്യത്യസ്ത കറൻസികളിലുള്ള തുകകൾ ഒരിക്കലും ഒരുമിച്ച് കൂട്ടില്ല.',
  'Export': 'എക്സ്പോർട്ട്',
  'Export as CSV': 'CSV ആയി എക്സ്പോർട്ട് ചെയ്യുക',
  'Export as PDF': 'PDF ആയി എക്സ്പോർട്ട് ചെയ്യുക',
  'Export Backup': 'ബാക്കപ്പ് എക്സ്പോർട്ട് ചെയ്യുക',
  'Import Backup': 'ബാക്കപ്പ് ഇംപോർട്ട് ചെയ്യുക',
  'Backups use the same file as the web app, so you can move records between the iPhone and the web app (which also backs up to Google Drive). Importing merges: records are matched by date and service, the newer one wins, and nothing is deleted.':
    'ബാക്കപ്പുകൾ വെബ് ആപ്പിന്റെ അതേ ഫയൽ ഉപയോഗിക്കുന്നു. അതിനാൽ iPhone-നും (Google Drive-ലേക്കും ബാക്കപ്പ് ചെയ്യുന്ന) വെബ് ആപ്പിനും ഇടയിൽ റെക്കോർഡുകൾ മാറ്റാം. ഇംപോർട്ട് ചെയ്യുമ്പോൾ റെക്കോർഡുകൾ ലയിപ്പിക്കും: തീയതിയും ശുശ്രൂഷയും നോക്കി ഒത്തുനോക്കും, പുതിയ റെക്കോർഡ് നിലനിൽക്കും, ഒന്നും ഇല്ലാതാക്കില്ല.',
  'Clear All Records': 'എല്ലാ റെക്കോർഡുകളും മായ്ക്കുക',
  'Clear all records?': 'എല്ലാ റെക്കോർഡുകളും മായ്ക്കണോ?',
  'This will permanently delete all {n} saved attendance records.': 'സേവ് ചെയ്ത {n} ഹാജർ റെക്കോർഡുകളും എന്നെന്നേക്കുമായി ഇല്ലാതാക്കും.',
  "The backup couldn't be created: {error}": 'ബാക്കപ്പ് തയ്യാറാക്കാനായില്ല: {error}',
  "The backup couldn't be read: {error}": 'ബാക്കപ്പ് വായിക്കാനായില്ല: {error}',
  'Nothing new: everything in this backup is already here.': 'പുതിയതൊന്നുമില്ല: ഈ ബാക്കപ്പിലുള്ളതെല്ലാം ഇതിനകം ഇവിടെയുണ്ട്.',
  'Merged 1 record from the backup.': 'ബാക്കപ്പിൽ നിന്ന് 1 റെക്കോർഡ് ലയിപ്പിച്ചു.',
  'Merged {n} records from the backup.': 'ബാക്കപ്പിൽ നിന്ന് {n} റെക്കോർഡുകൾ ലയിപ്പിച്ചു.',
  'That file is too large to be an MTC Counter backup.': 'എം.ടി.സി കൗണ്ടർ ബാക്കപ്പ് ആകാൻ കഴിയാത്തത്ര വലുതാണ് ആ ഫയൽ.',
  "That file isn't an MTC Counter backup.": 'ആ ഫയൽ എം.ടി.സി കൗണ്ടർ ബാക്കപ്പ് അല്ല.',
  'About': 'ആപ്പിനെക്കുറിച്ച്',
  'App': 'ആപ്പ്',
  'Version': 'പതിപ്പ്',
  'Platform': 'പ്ലാറ്റ്ഫോം',
  'MarThoma Church attendance tracking app for counting service attendees.':
    'ശുശ്രൂഷയിൽ പങ്കെടുക്കുന്നവരെ എണ്ണാനുള്ള മാർത്തോമ്മാ പള്ളി ഹാജർ ആപ്പ്.',
};

/// Every text, English → Malayalam, given the web app's Malayalam wording.
export function iosMalayalam(ml) {
  const out = {};
  for (const [english, source] of Object.entries(FROM_WEB)) {
    const text = typeof source === 'function' ? source(ml) : ml[source];
    if (!text) throw new Error(`No web wording "${source}" for "${english}"`);
    out[english] = text;
  }
  for (const [english, text] of Object.entries(IPHONE_ONLY)) {
    if (english in out) throw new Error(`"${english}" is listed twice`);
    out[english] = text;
  }
  return out;
}
