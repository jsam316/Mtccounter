// Malayalam for text that only the Android app has. Everything else in the
// Android app reuses the web app's and the iPhone app's wording
// (src/translations.js and tools/ios-translations.js).
//
// After any change to a tr("…") text in android/ or to a translation, run:
//   node tools/generate-android-data.js

export const ANDROID_ONLY = {
  'Backups use the same file as the web app and the iPhone app, so you can move records between them. Importing merges: records are matched by date and service, the newer one wins, and nothing is deleted.':
    'ബാക്കപ്പുകൾ വെബ് ആപ്പിന്റെയും iPhone ആപ്പിന്റെയും അതേ ഫയൽ ഉപയോഗിക്കുന്നു. അതിനാൽ അവയ്ക്കിടയിൽ റെക്കോർഡുകൾ മാറ്റാം. ഇംപോർട്ട് ചെയ്യുമ്പോൾ ലയിപ്പിക്കും: തീയതിയും ശുശ്രൂഷയും ഒത്തുനോക്കി പുതിയത് നിലനിർത്തും, ഒന്നും ഇല്ലാതാക്കില്ല.',
  'Records are kept only on this device. Export a backup now and then, and keep it somewhere else, such as Google Drive.':
    'റെക്കോർഡുകൾ ഈ ഉപകരണത്തിൽ മാത്രമാണ് സൂക്ഷിക്കുന്നത്. ഇടയ്ക്കിടെ ബാക്കപ്പ് എക്സ്പോർട്ട് ചെയ്ത് Google Drive പോലെ മറ്റൊരിടത്ത് സൂക്ഷിക്കുക.',
  'The backup was saved.': 'ബാക്കപ്പ് സേവ് ചെയ്തു.',
  "The file couldn't be created: {error}": 'ഫയൽ തയ്യാറാക്കാനായില്ല: {error}',
  'Delete': 'ഇല്ലാതാക്കുക',
  'Delete {name}': '{name} ഇല്ലാതാക്കുക',
  'Delete this record?': 'ഈ റെക്കോർഡ് ഇല്ലാതാക്കണോ?',
  'It will be permanently deleted from this device.': 'ഇത് ഈ ഉപകരണത്തിൽ നിന്ന് എന്നെന്നേക്കുമായി ഇല്ലാതാക്കും.',
  'Back': 'തിരികെ',
  'Previous chapter': 'മുൻ അദ്ധ്യായം',
  'Next chapter': 'അടുത്ത അദ്ധ്യായം',
  'Clear search': 'തിരയൽ മായ്ക്കുക',
  'No matching records.': 'യോജിക്കുന്ന റെക്കോർഡുകളില്ല.',
};
