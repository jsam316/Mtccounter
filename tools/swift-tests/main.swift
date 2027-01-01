// Logic tests for the iOS app's model code (no UI). Run by run.sh.
import Foundation

var failures = 0
var passed = 0
func check(_ ok: Bool, _ name: String, file: String = #file, line: Int = #line) {
    if ok { passed += 1 } else { failures += 1; print("FAIL [line \(line)]: \(name)") }
}
func day(_ iso: String) -> Date { ISODay.date(from: iso)! }

// MARK: ISO days

check(ISODay.string(day("2026-03-01")) == "2026-03-01", "ISO round-trip")
check(ISODay.date(from: "March 1, 2026") == nil, "not an ISO day")

// MARK: Backup (web app format)

let t0 = Date(timeIntervalSince1970: 1_790_000_000)
let morning = AttendanceRecord(date: "October 4, 2026", isoDate: "2026-10-04", service: "Morning", parish: "St. Thomas",
                               celebrant: "Rev. A", scriptureReference: "John 15:12-19",
                               rounds: [Round(male: 3, female: 4, timestamp: t0)], totalMale: 40, totalFemale: 50,
                               notes: "Harvest festival", savedDate: t0)
let legacy = AttendanceRecord(date: "September 6, 2026", celebrant: "Rev. B", scriptureReference: "",
                              rounds: [], totalMale: 30, totalFemale: 35, notes: "", savedDate: t0)
check(legacy.resolvedISODate == "2026-09-06", "older record's display date is understood")

let data = try! BackupCodec.encode(records: [morning, legacy], celebrants: ["Rev. A"], parishes: ["St. Thomas"], now: t0)
let json = String(data: data, encoding: .utf8)!
check(json.contains("\"app\" : \"MTC Counter\"") && json.contains("\"mtcHistory\""), "web-format envelope")
check(json.contains("\"date\" : \"2026-10-04\"") && json.contains("\"parishName\" : \"St. Thomas\""), "web field names and ISO dates")

let decoded = try! BackupCodec.decode(data)
let intoEmpty = BackupCodec.merge(local: [], localCelebrants: [], localParishes: [], backup: decoded)
check(intoEmpty.records.count == 2 && intoEmpty.changed == 2, "round-trip restores both records")
let restored = intoEmpty.records.first { $0.service == "Morning" }
check(restored?.total == 90 && restored?.isoDate == "2026-10-04" && restored?.notes == "Harvest festival"
      && restored?.rounds.count == 1 && restored?.scriptureReference == "John 15:12-19", "round-trip keeps every field")

// A backup exactly as the web app writes it.
let webJSON = """
{"version":"1.0","exportedAt":"2026-10-08T07:00:00.000Z","app":"MTC Counter","data":{
 "mtcHistory":[
  {"date":"2026-10-04","service":"Morning","parishName":"St. Thomas","celebrant":"Rev. A","coCelebrants":"","sermon":"S",
   "scripture":"John 15:12-19","male":45,"female":55,"total":100,"rounds":[],"timestamp":"2026-10-04T12:00:00.000Z"},
  {"date":"2026-10-04","service":"Evening","parishName":"St. Thomas","celebrant":"Rev. A","male":"10","female":12,
   "timestamp":"2026-10-04T18:00:00.000Z"}
 ],
 "savedCelebrants":["Rev. A","Rev. C"],"savedParishes":["Ebenezer"]}}
"""
let web = try! BackupCodec.decode(webJSON.data(using: .utf8)!)
check(web.data.mtcHistory.count == 2 && web.data.mtcHistory[1].male == 10, "lenient decoding of web records")
let merged = BackupCodec.merge(local: [morning, legacy], localCelebrants: ["Rev. A", "Rev. B"],
                               localParishes: ["St. Thomas"], backup: web)
check(merged.records.count == 3, "Evening added beside Morning; nothing deleted")
check(merged.records.first { $0.service == "Morning" }?.total == 100, "newer Morning record wins")
check(merged.changed == 2, "one added + one replaced")
check(merged.celebrants == ["Rev. A", "Rev. B", "Rev. C"] && merged.parishes == ["Ebenezer", "St. Thomas"], "names combined")
let older = try! BackupCodec.decode("""
{"version":"1.0","exportedAt":"x","app":"MTC Counter","data":{"mtcHistory":[
 {"date":"2026-10-04","service":"morning ","male":1,"female":1,"timestamp":"2020-01-01T00:00:00Z"}]}}
""".data(using: .utf8)!)
let kept = BackupCodec.merge(local: [morning], localCelebrants: [], localParishes: [], backup: older)
check(kept.records.count == 1 && kept.records[0].total == 90 && kept.changed == 0, "older record never overwrites; service match ignores case/space")

do {
    _ = try BackupCodec.decode("{\"version\":\"1\",\"exportedAt\":\"x\",\"app\":\"Other\",\"data\":{\"mtcHistory\":[]}}".data(using: .utf8)!)
    check(false, "foreign backup rejected")
} catch BackupError.notAnMtcBackup {
    check(true, "foreign backup rejected")
} catch {
    check(false, "foreign backup rejected with the right error")
}

// Older saved records (no isoDate/service keys) still decode.
let oldRecordJSON = """
{"id":"\(UUID().uuidString)","date":"May 3, 2026","celebrant":"Rev. A","scriptureReference":"","rounds":[],
 "totalMale":1,"totalFemale":2,"notes":"","savedDate":0}
"""
let oldRecord = try? JSONDecoder().decode(AttendanceRecord.self, from: oldRecordJSON.data(using: .utf8)!)
check(oldRecord?.service == "" && oldRecord?.isoDate == "" && oldRecord?.resolvedISODate == "2026-05-03", "older saved records still load")

// MARK: Offertory (same rules and the same sample as tests/offertory.test.js:
// the church's own filled-in sheet of 10 November 2026)

let kwd = OffertoryCurrency.find("KWD")!
check(kwd.denominations == ["20", "10", "5", "1", "0.500", "0.250", "0.100", "0.050", "0.020", "0.010", "0.005"], "KWD notes and coins match the paper form")
check(kwd.decimals == 3 && kwd.factor == 1000 && kwd.minorName == "fils", "KWD has 1000 fils")
check(kwd.minorUnits(of: "0.500") == 500 && kwd.minorUnits(of: "20") == 20000 && kwd.minorUnits(of: "0.005") == 5, "note and coin values")
let inr = OffertoryCurrency.find("INR")!
check(inr.minorUnits(of: "500") == 50000 && inr.factor == 100, "INR values")
check(OffertoryCurrency.find("USD")!.minorUnits(of: "0.25") == 25, "USD quarter")
check(OffertoryData.currencies.count == 17, "17 currencies")
for c in OffertoryData.currencies {
    let values = c.denominations.map { c.minorUnits(of: $0) }
    check(values == values.sorted(by: >) && Set(values).count == values.count && values.allSatisfy { $0 > 0 }, "\(c.code): descending, unique, positive")
}

var sample = Offertory.empty(currency: "KWD", venue: "NECK - Hall of Peace")
sample.specialLabel = "Family Day"
for (label, units) in ["10": 2, "1": 36, "0.500": 23, "0.250": 18, "0.100": 1, "0.050": 2] { sample.setUnits(units, .offertory, label) }
sample.setUnits(2, .birthday, "5")
sample.setUnits(4, .wedding, "10")
sample.setUnits(2, .special, "20")
sample.setUnits(6, .special, "10")

check(OffertoryMoney.format(sample.total(of: .offertory), kwd) == "72.200", "Offertory column total")
check(OffertoryMoney.format(sample.total(of: .birthday), kwd) == "10.000", "Birthday column total")
check(OffertoryMoney.format(sample.total(of: .wedding), kwd) == "40.000", "Wedding column total")
check(OffertoryMoney.format(sample.total(of: .special), kwd) == "100.000", "Special column total")
check(sample.totalMinor == 222200 && OffertoryMoney.plain(sample.totalMinor, kwd) == "KWD 222.200", "grand total")
check(sample.totalUnits("10") == 12 && sample.totalUnits("0.005") == 0, "Total column adds units across columns")
check(!sample.isEmpty && !sample.isSigned, "counted, not signed")
check(sample.printedColumns == [.offertory, .birthday, .wedding, .special], "extra columns not printed when unused")

// Amounts as text
check(OffertoryMoney.split(11500, kwd) == ("11", "500") && OffertoryMoney.split(100, kwd) == ("0", "100"), "split into the form's two cells")
check(OffertoryMoney.format(125050, inr) == "1,250.50" && OffertoryMoney.format(1234567890, inr) == "12,345,678.90", "thousands commas")
check(OffertoryMoney.decimal(125050, inr) == "1250.50", "plain decimal for spreadsheets")
check(OffertoryMoney.inWords(222200, kwd) == "Two hundred and twenty-two Kuwaiti Dinars and 200/1000 fils", "amount in words")
check(OffertoryMoney.inWords(1000, kwd) == "One Kuwaiti Dinar only", "one dinar")
check(OffertoryMoney.inWords(125050, inr) == "One thousand two hundred and fifty Indian Rupees and 50/100 paise", "rupees in words")
check(OffertoryMoney.inWords(500, kwd) == "Zero Kuwaiti Dinars and 500/1000 fils", "under one dinar")
check(OffertoryMoney.words(0) == "zero" && OffertoryMoney.words(19) == "nineteen" && OffertoryMoney.words(40) == "forty", "small numbers")
check(OffertoryMoney.words(101) == "one hundred and one" && OffertoryMoney.words(1005) == "one thousand and five", "hundreds and thousands")
check(OffertoryMoney.words(12345) == "twelve thousand three hundred and forty-five" && OffertoryMoney.words(2000000) == "two million", "larger numbers")

// The printed sheet
let rep = sample.report(parish: "St. Thomas Mar Thoma Church - Kuwait", isoDate: "2026-11-10")
check(rep.church == "ST. THOMAS MAR THOMA CHURCH - KUWAIT" && rep.date == "10 November 2026" && rep.venue == "NECK - Hall of Peace", "sheet heading")
check(rep.columns == ["OFFERTORY", "BIRTHDAY", "WEDDING", "FAMILY DAY", "TOTAL"] && rep.subheads == ["UNIT", "KWD", "FILS"], "sheet columns")
check(rep.rows.count == 11 && rep.rows[1].label == "10", "one row per note or coin")
check(rep.rows[1].cells == [
    .init(unit: "2", major: "20", minor: "000"), .init(unit: "", major: "", minor: ""),
    .init(unit: "4", major: "40", minor: "000"), .init(unit: "6", major: "60", minor: "000"),
    .init(unit: "12", major: "120", minor: "000"),
], "the 10 KWD row")
check(rep.rows[4].cells[0] == .init(unit: "23", major: "11", minor: "500"), "the half-dinar cell")
check(rep.totals.map { $0.major + "." + $0.minor } == ["72.200", "10.000", "40.000", "100.000", "222.200"] && rep.totalLabel == "TOTAL KWD", "total row")
check(rep.wordsLabel == "(Amount in words) Kuwaiti Dinar :" && rep.words == "Two hundred and twenty-two Kuwaiti Dinars and 200/1000 fils", "words on the sheet")
check(Offertory.empty().report(parish: "  ", isoDate: "bad").church == "MAR THOMA CHURCH", "default church name")
check(sample.summaryLines == ["Offertory: KWD 72.200", "Birthday: KWD 10.000", "Wedding: KWD 40.000", "Family Day: KWD 100.000", "Total offertory: KWD 222.200"], "shared summary")

// Family Day and Upakoshanam: counted, printed only when used
var more = sample
more.setUnits(1, .familyDay, "20"); more.setUnits(3, .familyDay, "0.500"); more.setUnits(4, .upakoshanam, "5")
check(more.total(of: .familyDay) == 21500 && more.total(of: .upakoshanam) == 20000 && more.totalMinor == 263700, "extra columns add to the total")
check(more.report(parish: "", isoDate: "").columns == ["OFFERTORY", "BIRTHDAY", "WEDDING", "FAMILY DAY", "FAMILY DAY", "UPAKOSHANAM", "TOTAL"], "extra columns printed when used")
check(more.report(parish: "", isoDate: "").rows[0].cells.count == 7, "seven groups per row")

// Counting rules
var edit = Offertory.empty(currency: "KWD")
edit.setUnits(5, .offertory, "7")              // not a KWD note
edit.setUnits(-3, .offertory, "20")
edit.setUnits(1_000_000, .offertory, "10")
check(edit.units(.offertory, "7") == 0 && edit.units(.offertory, "20") == 0 && edit.units(.offertory, "10") == Offertory.maxUnits, "unknown notes, negatives and huge counts")
edit.setUnits(0, .offertory, "10")
check(edit.isEmpty, "zero removes the count")
let asINR = sample.changingCurrency(to: "INR")
check(asINR.currency == "INR" && asINR.units(.offertory, "10") == 2 && asINR.units(.offertory, "0.500") == 0 && asINR.units(.special, "20") == 2, "currency change keeps only shared notes and coins")
check(sample.losesCounts(changingTo: "INR") && !Offertory.empty().losesCounts(changingTo: "INR"), "knows when a change drops counts")
check(sample.changingCurrency(to: "XXX").currency == "KWD", "unknown currency falls back")

// Signatures
var signed = sample
signed.signatures[0] = OffertorySignature(name: "  Thomas Mathew  ", strokes: [[100, 500, 300, 200, 520, 800], [900, 500]], color: "blue")
check(signed.isSigned && signed.signatures[0].name == "Thomas Mathew" && signed.signatures[0].color == "blue", "signed sheet")
let messy = OffertorySignature(name: String(repeating: "x", count: 100), strokes: [[-5, 2000, 7, 11, 9], [1], [], [3, 4]], color: "yellow")
check(messy.strokes == [[0, 1000, 7, 11], [3, 4]] && messy.color == "black" && messy.name.count == 60, "bad signature data is clamped")
check(OffertorySignature(strokes: Array(repeating: [1, 2], count: 500)).strokes.count == OffertorySignature.maxStrokes, "stroke count is capped")
check(OffertorySignature.inks.map { $0.key } == ["black", "blue", "navy"] && OffertorySignature.ink("nope").key == "black", "three pen colours")
check(signed.report(parish: "", isoDate: "").signatures[0].strokes.count == 2 && signed.totalMinor == sample.totalMinor, "signature reaches the sheet, amounts unchanged")

// The web app's JSON, both ways
let webSheetJSON = """
{"currency":"KWD","venue":"<b>Hall</b>","specialLabel":"Family Day","hacked":true,"total":9e9,"totalMinor":9000000000000,
 "counts":{"offertory":{"20":2,"0.500":"3","7":99,"10":-4},"bogus":{"20":5},"wedding":{"10":4.0}},
 "signatures":[{"name":"A","color":"red;x","strokes":[[1,2,99999,-5],"x",[5]]}]}
"""
let webSheet = try! JSONDecoder().decode(Offertory.self, from: webSheetJSON.data(using: .utf8)!)
check(webSheet.counts == ["offertory": ["20": 2, "0.500": 3], "wedding": ["10": 4]], "web sheet: unknown keys, notes and negatives dropped")
check(webSheet.totalMinor == 81500, "web sheet: total recalculated, not trusted")
check(webSheet.signatures.count == 2 && webSheet.signatures[0].color == "black", "web sheet: two signatures, colour cleaned")
check(webSheet.venue == "<b>Hall</b>", "text is kept as text")
let reencoded = String(data: try! JSONEncoder().encode(sample), encoding: .utf8)!
check(reencoded.contains("\"totalMinor\":222200") && reencoded.contains("\"familyDay\":{}") && reencoded.contains("\"upakoshanam\":{}"), "writes the web app's shape")
check(try! JSONDecoder().decode(Offertory.self, from: reencoded.data(using: .utf8)!) == sample, "sheet round-trips")
check((try? JSONDecoder().decode(Offertory.self, from: "{}".data(using: .utf8)!))?.isEmpty == true, "empty object is an empty sheet")

// A record keeps its sheet through a backup
let withSheet = AttendanceRecord(date: "November 10, 2026", isoDate: "2026-11-10", service: "", parish: "St. Thomas",
                                 celebrant: "Rev. A", scriptureReference: "", rounds: [], totalMale: 86, totalFemale: 107,
                                 notes: "", savedDate: t0, offertory: signed)
let sheetBackup = try! BackupCodec.decode(try! BackupCodec.encode(records: [withSheet, morning], celebrants: [], parishes: [], now: t0))
let sheetMerged = BackupCodec.merge(local: [], localCelebrants: [], localParishes: [], backup: sheetBackup)
let backFromBackup = sheetMerged.records.first { $0.isoDate == "2026-11-10" }
check(backFromBackup?.offertory == signed, "offertory and signatures survive a backup")
check(sheetMerged.records.first { $0.service == "Morning" }?.offertory == nil, "a record without a sheet stays without one")
let storedRecord = try! JSONDecoder().decode(AttendanceRecord.self, from: try! JSONEncoder().encode(withSheet))
check(storedRecord.offertory == signed, "record with a sheet saves and loads")
check(oldRecord?.offertory == nil, "older saved records have no sheet")

// MARK: Hardening: a hostile backup

let hostile = """
{"version":"1.0","exportedAt":"x","app":"MTC Counter","data":{"mtcHistory":[
  {"date":"2026-11-17","service":{"x":1},"parishName":"=HYPERLINK(1)","celebrant":"A\\u0000B\\u0007C","sermon":"\(String(repeating: "s", count: 900))",
   "male":"5","female":-9,"total":1e308,"rounds":[{"male":"x"},{"male":1,"female":2},7],"timestamp":"junk",
   "offertory":{"currency":"KWD","totalMinor":9e15,"counts":{"offertory":{"20":3}}}},
  {"date":12345},
  null,
  "junk",
  {"service":"no date"},
  {"date":"   ","male":1,"female":1}
 ],"savedCelebrants":["Rev. A",7,null,"  ","Rev. A","Rev. B"],"savedParishes":"not a list"}}
"""
let hostileBackup = try! BackupCodec.decode(hostile.data(using: .utf8)!)
check(hostileBackup.data.mtcHistory.count == 2, "unusable entries are skipped, not fatal")
let cleaned = BackupCodec.merge(local: [morning], localCelebrants: ["Rev. Z"], localParishes: ["St. Thomas"], backup: hostileBackup)
check(cleaned.records.count == 2 && cleaned.changed == 1, "only the one usable record is merged; local data is kept")
let hr = cleaned.records.first { $0.isoDate == "2026-11-17" }
check(hr?.service == "" && hr?.celebrant == "ABC" && hr?.sermon.count == 200, "wrong types dropped, control characters removed, text capped")
check(hr?.totalMale == 5 && hr?.totalFemale == 0 && hr?.total == 5, "counts corrected and total recalculated")
check(hr?.rounds.count == 1 && hr?.rounds.first?.total == 3, "bad rounds skipped")
check(hr?.offertory?.totalMinor == 60000, "offertory total recalculated")
check(cleaned.celebrants == ["Rev. A", "Rev. B", "Rev. Z"] && cleaned.parishes == ["St. Thomas"], "names cleaned and de-duplicated")
check(BackupCodec.cleanCount(2_000_000_000) == BackupCodec.maxCount && BackupCodec.cleanCount(-1) == 0, "counts are bounded")
check(BackupCodec.cleanText("  two\nlines\t ok  ", 50) == "two\nlines\t ok", "normal text is untouched")

do {
    _ = try BackupCodec.decode(Data(count: BackupCodec.maxFileBytes + 1))
    check(false, "oversized backup refused")
} catch BackupError.tooLarge {
    check(true, "oversized backup refused")
} catch {
    check(false, "oversized backup refused with the right error")
}

// CSV cells cannot run as spreadsheet formulas
check(BackupCodec.csvCell("St. Thomas") == "\"St. Thomas\"" && BackupCodec.csvCell("He said \"hi\"") == "\"He said \"\"hi\"\"\"", "normal CSV quoting")
check(BackupCodec.csvCell("=HYPERLINK(\"x\")") == "\"'=HYPERLINK(\"\"x\"\")\"", "formula is made text")
for start in ["=", "+", "-", "@", "\t", "\r"] { check(BackupCodec.csvCell(start + "cmd").hasPrefix("\"'"), "cell starting with \(start.debugDescription)") }
check(BackupCodec.csvCell("a=b") == "\"a=b\"" && BackupCodec.csvCell("") == "\"\"", "only the first character matters")

// MARK: Offertory statistics

var second = Offertory.empty(currency: "KWD")
second.setUnits(3, .offertory, "20"); second.setUnits(1, .offertory, "0.500"); second.setUnits(2, .upakoshanam, "5")
var rupees = Offertory.empty(currency: "INR")
rupees.setUnits(4, .offertory, "500"); rupees.setUnits(5, .offertory, "100")
let sheets = [sample, second, Offertory.empty(), rupees]
let used = OffertorySummary.currencies(in: sheets)
check(used.map { $0.code } == ["KWD", "INR"] && used.map { $0.services } == [2, 1], "currencies, most used first; empty sheets ignored")
let st = OffertorySummary.summarize(sheets, currency: "KWD")
check(st.services == 2 && st.total == 292700 && st.average == 146350, "KWD totals and average")
check(st.highest == 222200 && st.lowest == 70500, "highest and lowest service")
check(st.columns[.offertory] == 132700 && st.columns[.special] == 100000 && st.columns[.upakoshanam] == 10000 && st.columns[.familyDay] == 0, "by type")
check(st.columns.values.reduce(0, +) == st.total, "types add up to the total")
check(st.columnsShown == [.offertory, .birthday, .wedding, .special, .upakoshanam], "extra types listed only when used")
let stINR = OffertorySummary.summarize(sheets, currency: "INR")
check(stINR.services == 1 && stINR.total == 250000 && stINR.average == 250000, "currencies are kept apart")
let stNone = OffertorySummary.summarize(sheets, currency: "USD")
check(stNone.services == 0 && stNone.total == 0 && stNone.average == 0, "no services in a currency")

// MARK: Service details (entered before counting starts)

var sd = ServiceDetails()
sd.serviceDate = day("2026-01-18")
check(sd.sermon == "" && sd.scriptureString == "", "choosing a date fills in no sermon or reading")
check(sd.isoDate == "2026-01-18", "service date as ISO")

var sc = ServiceDetails()
check(sc.scriptureString == "", "no book, no reference")
sc.scriptureBook = "Psalms"
sc.scriptureChapter = 23
check(sc.scriptureString == "Psalms 23", "book and chapter")
sc.verseFrom = "1"
sc.verseTo = "1"
check(sc.scriptureString == "Psalms 23:1", "single verse")
sc.verseTo = "6"
check(sc.scriptureString == "Psalms 23:1-6", "verse range")

var co = ServiceDetails()
co.selectedCoCelebrants = ["Rev. B", "Rev. A"]
co.coCelebrantsText = "typed names"
check(co.coCelebrants(fromList: true) == "", "co-celebrants switched off")
co.coCelebrantsEnabled = true
check(co.coCelebrants(fromList: true) == "Rev. A, Rev. B" && co.coCelebrants(fromList: false) == "typed names", "picked or typed co-celebrants")

var rc = ServiceDetails()
rc.serviceDate = day("2026-11-10")
rc.service = " Morning "
rc.parish = "St. Thomas"
check(rc.recap.hasSuffix(" · Morning · St. Thomas") && rc.recap.contains("10"), "one-line recap: \(rc.recap)")
check(ServiceDetails().isBlank && !rc.isBlank, "blank until something is entered")

var done = rc
done.celebrant = "Rev. A"
done.sermon = "S"
done.notes = "n"
let nextDetails = done.nextService(on: day("2026-11-17"))
check(nextDetails.parish == "St. Thomas" && nextDetails.celebrant == "Rev. A", "next service keeps the parish and celebrant")
check(nextDetails.sermon == "" && nextDetails.service == "" && nextDetails.notes == ""
      && nextDetails.isoDate == "2026-11-17", "next service starts otherwise empty on the new date")
check((try? JSONDecoder().decode(ServiceDetails.self, from: try! JSONEncoder().encode(done))) == done, "details save and load")
let lenientDetails = try? JSONDecoder().decode(ServiceDetails.self, from: "{\"service\":5,\"scriptureChapter\":-3,\"parish\":\"P\"}".data(using: .utf8)!)
check(lenientDetails?.service == "" && lenientDetails?.scriptureChapter == 1 && lenientDetails?.parish == "P", "damaged saved details fall back to defaults")

// MARK: Offertory sent from the Watch

var watchSheet = Offertory.empty(currency: "KWD")
watchSheet.setUnits(3, .offertory, "20")
watchSheet.setUnits(2, .upakoshanam, "5")
let sent = OffertoryTransfer.encode(watchSheet)!
check(OffertoryTransfer.decode(sent) == watchSheet, "a sheet survives the trip from the watch")
check(OffertoryTransfer.decode(OffertoryTransfer.encode(Offertory.empty())!) == nil, "an empty sheet is not offered")
check(OffertoryTransfer.decode(Data("junk".utf8)) == nil, "junk is ignored")
check(OffertoryTransfer.decode(Data(count: OffertoryTransfer.maxBytes + 1)) == nil, "oversized data is ignored")

var phoneSheet = Offertory.empty(currency: "INR", venue: "Hall of Peace")
phoneSheet.specialLabel = "Harvest"
phoneSheet.setUnits(9, .offertory, "500")
let adopted = phoneSheet.adopting(watchSheet)
check(adopted?.currency == "KWD" && adopted?.counts == watchSheet.counts, "the watch's counts and currency are used")
check(adopted?.venue == "Hall of Peace" && adopted?.specialLabel == "Harvest", "the phone's venue and special name are kept")
check(adopted?.totalMinor == 70000, "total from the watch's counts")
var signedPhone = phoneSheet
signedPhone.signatures[0].strokes = [[1, 2, 3, 4]]
check(signedPhone.adopting(watchSheet) == nil, "a signed sheet is never changed")
// One signature locks until it is cleared; both lock for good.
var lockTest = watchSheet
let lockCounts = lockTest.counts
let lockColumn = OffertoryColumn.offertory, lockLabel = lockTest.currencyInfo.denominations[0]
let lockUnits = lockTest.units(lockColumn, lockLabel)
lockTest.signatures[0].strokes = [[1, 2, 3, 4]]
lockTest.setUnits(77, lockColumn, lockLabel)
check(lockTest.isReadOnly && !lockTest.locked && lockTest.counts == lockCounts, "one signature locks the counts")
lockTest.signatures[0].strokes = []
lockTest.setUnits(77, lockColumn, lockLabel)
check(lockTest.units(lockColumn, lockLabel) == 77, "clearing the only signature unlocks them")
lockTest.setUnits(lockUnits, lockColumn, lockLabel)
for i in 0..<2 { lockTest.signatures[i].strokes.append([1, 2, 3, 4]) }
check(lockTest.locked, "both signatures lock the sheet")
for i in 0..<2 { lockTest.signatures[i].strokes = [] }
lockTest.setUnits(77, lockColumn, lockLabel)
check(lockTest.isReadOnly && lockTest.counts == lockCounts, "clearing both signatures does not unlock it")
check(lockTest.changingCurrency(to: "INR") == lockTest, "nor can its currency change")
check(lockTest.adopting(watchSheet) == nil, "nor can the watch replace it")
check(OffertoryTransfer.decode(OffertoryTransfer.encode(lockTest)!) == lockTest, "the lock is stored and sent")
check(phoneSheet.adopting(lockTest)?.locked == true, "a locked watch sheet arrives locked")
check(adopted?.isSigned == false, "an unsigned watch sheet arrives unsigned")
var signedOnWatch = watchSheet
signedOnWatch.signatures[0] = OffertorySignature(name: "Thomas Mathew", strokes: [[100, 500, 300, 200]], color: "navy")
let fromSignedWatch = OffertoryTransfer.decode(OffertoryTransfer.encode(signedOnWatch)!)
check(fromSignedWatch?.signatures[0] == signedOnWatch.signatures[0], "a watch signature survives the trip")
let adoptedSigned = phoneSheet.adopting(fromSignedWatch!)
check(adoptedSigned?.isSigned == true && adoptedSigned?.signatures[0].name == "Thomas Mathew"
      && adoptedSigned?.signatures[0].color == "navy", "the watch's signatures come with its sheet")
check(adoptedSigned.map { $0.report(parish: "", isoDate: "").signatures[0].strokes.count } == 1, "and reach the PDF")

// MARK: Offertory statistics sent to the Watch

var utc = Calendar(identifier: .gregorian)
utc.timeZone = TimeZone(identifier: "UTC")!
let statsNow = ISO8601DateFormatter().date(from: "2026-11-20T12:00:00Z")!
var octSheet = Offertory.empty(currency: "KWD")
octSheet.setUnits(5, .offertory, "20")                                  // 100.000 in October
var lastYear = Offertory.empty(currency: "KWD")
lastYear.setUnits(4, .offertory, "20")                                  // 80.000 in 2025
let statsServices: [(isoDate: String, sheet: Offertory)] = [
    (isoDate: "2026-11-10", sheet: sample),                             // 222.200
    (isoDate: "2026-11-17", sheet: second),                             // 70.500
    (isoDate: "2026-11-29", sheet: rupees),                             // INR 2,500.00
    (isoDate: "2026-10-06", sheet: octSheet),
    (isoDate: "2025-11-09", sheet: lastYear),
]
let statsReport = OffertoryStatsReport.make(from: statsServices, now: statsNow, calendar: utc, locale: Locale(identifier: "en_US"))
check(statsReport.periods.map { $0.key } == ["month", "year", "all"], "three periods")
check(statsReport.periods[0].label == "November 2026" && statsReport.periods[1].label == "2026", "period labels")
let novKWD = statsReport.periods[0].figures.first { $0.currency == "KWD" }
check(statsReport.periods[0].figures.map { $0.currency } == ["KWD", "INR"], "this month: KWD then INR")
check(novKWD?.services == 2 && novKWD?.total == 292700 && novKWD?.average == 146350, "this month's KWD totals")
check(novKWD?.highest == 222200 && novKWD?.lowest == 70500, "this month's highest and lowest")
check(novKWD?.amount(.upakoshanam) == 10000 && novKWD?.columnsShown.contains(.upakoshanam) == true
      && novKWD?.columnsShown.contains(.familyDay) == false, "by type, extra columns only when used")
check(novKWD?.share(.offertory) == 45, "share of the total")
check(statsReport.periods[1].figures.first { $0.currency == "KWD" }?.total == 392700, "this year adds October")
check(statsReport.periods[2].figures.first { $0.currency == "KWD" }?.services == 4, "all time adds last year")
check(statsReport.periods[2].figures.first { $0.currency == "INR" }?.total == 250000, "currencies stay apart")
let emptyReport = OffertoryStatsReport.make(from: [], now: statsNow, calendar: utc)
check(emptyReport.periods.allSatisfy { $0.figures.isEmpty }, "no offertories, no figures")
let statsData = try! JSONEncoder().encode(statsReport)
check(OffertoryStatsReport.decode(statsData) == statsReport, "the report survives the trip to the watch")
check(OffertoryStatsReport.decode(Data("junk".utf8)) == nil && OffertoryStatsReport.decode(Data(count: OffertoryStatsReport.maxBytes + 1)) == nil, "junk and oversized data ignored")

// MARK: App language: Malayalam on screen, the same data underneath

var langRecord = AttendanceRecord(date: "November 10, 2026", isoDate: "2026-11-10", celebrant: "Rev. A", scriptureReference: "",
                                  rounds: [], totalMale: 4, totalFemale: 5, notes: "", savedDate: day("2026-11-10"))
langRecord.offertory = Offertory.empty(currency: "KWD")
langRecord.offertory?.setUnits(3, .birthday, "5")
var langDetails = ServiceDetails()
langDetails.serviceDate = day("2026-11-10")
let englishDate = langDetails.displayDate
let englishPDF = langRecord.offertory!.report(parish: "St. Thomas", isoDate: "2026-11-10")
let englishLines = langRecord.offertory!.shownSummaryLines

check(AppLanguage.current == .english && tr("Male") == "Male", "English unless chosen")
check(tr("Round {n}", ["n": 3]) == "Round 3", "values filled in, English")
check(langRecord.shownDate == "November 10, 2026" && langDetails.shownRecap == langDetails.recap, "English dates as before")
check(englishLines == langRecord.offertory!.summaryLines, "English offertory summary as before")

AppLanguage.current = .malayalam
check(tr("Male") == "പുരുഷൻ" && tr("Round {n}", ["n": 3]) == "റൗണ്ട് 3", "Malayalam text, values filled in")
check(tr("Total") != tr("Total", context: "offertory"), "one English word, two translations")
check(tr("Not translated {n}", ["n": 1]) == "Not translated 1", "untranslated text falls back to English")
check(langRecord.shownDate.contains("നവംബർ") && langRecord.shownDate.contains("2026"), "Malayalam date: \(langRecord.shownDate)")
check(langRecord.date == "November 10, 2026" && langDetails.displayDate == englishDate, "the date that is stored doesn't change")
check(langRecord.offertory!.shownTitle(of: .birthday) == "ജന്മദിനം" && OffertoryColumn.birthday.title == "Birthday",
      "column names: Malayalam on screen, English in CSV files")
langRecord.offertory?.specialLabel = "Harvest"
check(langRecord.offertory!.shownTitle(of: .special) == "Harvest", "a name typed by the user is kept")
langRecord.offertory?.specialLabel = ""
check(langRecord.offertory!.report(parish: "St. Thomas", isoDate: "2026-11-10") == englishPDF, "the offertory PDF stays in English")
AppLanguage.current = .english

// MARK: Statistics by period and parish (same samples as tests/stats.test.js)

func service(_ iso: String, _ male: Int, _ female: Int, parish: String = "St. Thomas", label: String = "",
             sheet: Offertory? = nil) -> DatedRecord {
    DatedRecord(AttendanceRecord(date: iso, isoDate: iso, service: label, parish: parish, celebrant: "Rev. A",
                                 scriptureReference: "", rounds: [], totalMale: male, totalFemale: female,
                                 notes: "", savedDate: t0, offertory: sheet))
}
let statHistory = [
    service("2026-10-04", 40, 50), service("2026-10-04", 10, 12, label: "Evening"), service("2026-10-11", 42, 48),
    service("2026-10-11", 20, 25, parish: "Ebenezer"),
    service("2026-09-06", 30, 35), service("2026-09-13", 31, 36),
    service("2025-10-05", 35, 40),
    service("2026-03-01", 25, 30, parish: "Not specified"),
]
let october = StatisticsPeriod.month(year: 2026, month: 10)
check(Statistics.filter(statHistory, period: october).map { $0.isoDate }
      == ["2026-10-04", "2026-10-04", "2026-10-11", "2026-10-11"], "filter by month, oldest first")
check(Statistics.filter(statHistory, period: october, parish: "St. Thomas").count == 3, "filter by parish")
check(Statistics.filter(statHistory, period: .year(2026)).count == 7
      && Statistics.filter(statHistory, period: .all).count == statHistory.count, "filter by year and all time")
check(Statistics.parishes(in: statHistory) == ["Ebenezer", "St. Thomas"], "parishes: distinct, sorted, without Not specified")

let octStats = Statistics(statHistory, period: october, parish: "St. Thomas")
check(octStats.attendance.services == 3 && octStats.attendance.total == 202 && octStats.attendance.male == 92
      && octStats.attendance.female == 110 && octStats.attendance.average == 67, "attendance totals and rounded average")
check(octStats.attendance.highest?.isoDate == "2026-10-04" && octStats.attendance.lowest?.record.service == "Evening",
      "highest (the first of equals) and lowest service")
check(octStats.attendanceChanges.map { $0.percent } == [2, -11], "average compared with September 2026 and October 2025")
check(octStats.offertory == nil && octStats.currencies.isEmpty, "no offertory figures when none was counted")
let noStats = Statistics([], period: october)
check(noStats.attendance.average == 0 && noStats.attendance.highest == nil && noStats.attendanceChanges.isEmpty, "nothing recorded")

check(Statistics.percentChange(110, from: 100) == 10 && Statistics.percentChange(90, from: 100) == -10
      && Statistics.percentChange(50, from: 0) == nil, "percent change, and nothing to compare with")
check(Statistics.percentChange(39, from: 40) == -2 && Statistics.percentChange(41, from: 40) == 3, "halves round as in the web app")

check(october.comparisons.map { $0.period } == [.month(year: 2026, month: 9), .month(year: 2025, month: 10)],
      "a month compares with the previous month and the same month last year")
check(StatisticsPeriod.month(year: 2026, month: 1).comparisons[0].period == .month(year: 2025, month: 12), "January compares with December")
check(StatisticsPeriod.month(year: 2026, month: 12).shifted(by: 1) == .month(year: 2027, month: 1), "December steps to January")
check(StatisticsPeriod.year(2026).comparisons.map { $0.period } == [.year(2025)] && StatisticsPeriod.all.comparisons.isEmpty,
      "a year compares with the previous year; all time with nothing")
let enUS = Locale(identifier: "en_US")
check(october.label(locale: enUS) == "October 2026" && StatisticsPeriod.year(2026).label() == "2026"
      && october.comparisons.map { $0.label(locale: enUS) } == ["Sep", "Oct 2025"], "period labels")
check(StatisticsPeriod.current(.month, date: statsNow, timeZone: utc.timeZone) == .month(year: 2026, month: 11)
      && StatisticsPeriod.current(.year, date: statsNow, timeZone: utc.timeZone) == .year(2026), "the current period")

let offHistory = [
    service("2026-11-10", 40, 50, sheet: sample),                       // 222.200
    service("2026-11-17", 40, 50, sheet: second),                       // 70.500
    service("2026-11-24", 40, 50),                                      // no offertory counted
    service("2026-11-29", 40, 50, sheet: rupees),                       // INR 2,500.00
    service("2026-10-06", 40, 50, sheet: octSheet),                     // 100.000
]
let november = StatisticsPeriod.month(year: 2026, month: 11)
let novStats = Statistics(offHistory, period: november)
check(novStats.currencies == ["KWD", "INR"] && novStats.offertory?.summary.currency == "KWD", "the most used currency is shown first")
check(novStats.offertory?.summary.total == 292700 && novStats.offertory?.summary.services == 2
      && novStats.offertory?.summary.average == 146350, "one currency's total, never mixed with another")
check(novStats.offertory?.highestDate == "2026-11-10" && novStats.offertory?.lowestDate == "2026-11-17", "dates of the highest and lowest offertory")
check(novStats.offertory?.changes.map { $0.percent } == [46], "average offertory compared with October")
check(novStats.offertory?.summary.share(of: .offertory) == 45, "share of the total by type")
let novINR = Statistics(offHistory, period: november, currency: "INR")
check(novINR.offertory?.summary.total == 250000 && novINR.offertory?.changes.isEmpty == true, "a picked currency is compared only with itself")
check(Statistics(offHistory, period: october, currency: "INR").offertory?.summary.currency == "KWD", "a currency not used in the period falls back")

let undated = DatedRecord(AttendanceRecord(date: "sometime", celebrant: "", scriptureReference: "", rounds: [], totalMale: 1,
                                           totalFemale: 1, notes: "", savedDate: t0))
check(Statistics.filter([undated], period: .all).count == 1 && Statistics.filter([undated], period: .year(2026)).isEmpty,
      "a record without a readable date counts only towards all time")
check(Statistics.filter([DatedRecord(legacy)], period: .month(year: 2026, month: 9)).count == 1, "an older record is dated from its display date")

// A full report (every currency, every column) and a long signature must fit.
var everyCurrency: [(isoDate: String, sheet: Offertory)] = []
for c in OffertoryData.currencies {
    var s = Offertory.empty(currency: c.code)
    for col in OffertoryColumn.allCases { s.setUnits(Offertory.maxUnits, col, c.denominations[0]) }
    everyCurrency.append((isoDate: "2026-11-10", sheet: s))
}
let fullReport = OffertoryStatsReport.make(from: everyCurrency, now: statsNow, calendar: utc)
check(fullReport.periods[0].figures.count == OffertoryData.currencies.count, "every currency is reported")
check(OffertoryStatsReport.decode(try! JSONEncoder().encode(fullReport)) == fullReport, "the largest report still fits")
var longSigned = everyCurrency[0].sheet
for i in 0..<2 {
    let strokes: [[Int]] = (0..<20).map { (s: Int) -> [Int] in (0..<200).map { (n: Int) -> Int in (n * 7 + s) % 1001 } }
    longSigned.signatures[i] = OffertorySignature(name: "മാത്യു", strokes: strokes, color: "blue")
}
let longData = OffertoryTransfer.encode(longSigned)!
check(longData.count < 64 * 1024 && OffertoryTransfer.decode(longData) == longSigned, "a sheet with two long signatures fits and survives")
check(OffertoryStatsReport.decode(sent) == nil, "a sheet is not mistaken for statistics")
check(OffertoryTransfer.decode(statsData) == nil, "statistics are not mistaken for a sheet")

// MARK: What each app does with what arrives, and what it keeps when closed

func scratchDefaults(_ name: String) -> UserDefaults {
    let suite = "mtc.swift-tests." + name
    let d = UserDefaults(suiteName: suite)!
    d.removePersistentDomain(forName: suite)
    return d
}

let phoneDefaults = scratchDefaults("phone")
let phone = AppState(defaults: phoneDefaults)
phone.receiveWatchOffertory(sent, sentAt: 100)
check(phone.incomingWatchOffertory == watchSheet, "a sheet from the watch is offered")
phone.acceptWatchOffertory()
check(phone.offertory.counts == watchSheet.counts && phone.incomingWatchOffertory == nil, "using it fills the phone's sheet")
phone.receiveWatchOffertory(sent, sentAt: 100)
check(phone.incomingWatchOffertory == nil, "the same sheet is not offered twice")
let phoneAgain = AppState(defaults: phoneDefaults)
phoneAgain.receiveWatchOffertory(sent, sentAt: 100)
check(phoneAgain.incomingWatchOffertory == nil, "nor after the app is reopened")
phone.receiveWatchOffertory(Data("junk".utf8), sentAt: 101)
check(phone.incomingWatchOffertory == nil, "a damaged sheet is not offered")
let signedData = OffertoryTransfer.encode(signedOnWatch)!
phone.receiveWatchOffertory(signedData, sentAt: 102)
phone.ignoreWatchOffertory()
check(phone.incomingWatchOffertory == nil && !phone.offertory.isSigned, "an ignored sheet changes nothing")
phone.receiveWatchOffertory(signedData, sentAt: 103)
phone.acceptWatchOffertory()
check(phone.offertory.isSigned, "a signed sheet arrives signed")
let signedCounts = phone.offertory.counts
phone.receiveWatchOffertory(longData, sentAt: 104)
phone.acceptWatchOffertory()
check(phone.offertory.counts == signedCounts, "the phone's signed sheet is not replaced")

let watchDefaults = scratchDefaults("watch")
let watch = WatchAppState(defaults: watchDefaults)
watch.updateStatistics(statsReport)
watch.updateStatistics(OffertoryStatsReport.make(from: [], now: statsNow.addingTimeInterval(-60), calendar: utc))
check(watch.offertoryStats == statsReport, "older statistics don't replace newer ones")
let newerReport = OffertoryStatsReport.make(from: statsServices, now: statsNow.addingTimeInterval(60), calendar: utc)
watch.updateStatistics(newerReport)
watch.offertory = signedOnWatch
let watchReopened = WatchAppState(defaults: watchDefaults)
check(watchReopened.offertoryStats == newerReport, "newer statistics are used, and kept when the watch app closes")
check(watchReopened.offertory == signedOnWatch, "the watch's sheet is kept when the app closes")

phone.male = 6
phone.female = 9
let phoneReopened = AppState(defaults: phoneDefaults)
check(phoneReopened.male == 6 && phoneReopened.female == 9,
      "the phone's count is kept when the app closes (got \(phoneReopened.male) and \(phoneReopened.female))")
watch.male = 6
watch.female = 9
let watchRecount = WatchAppState(defaults: watchDefaults)
check(watchRecount.male == 6 && watchRecount.female == 9,
      "the watch's count is kept when the app closes (got \(watchRecount.male) and \(watchRecount.female))")

phone.language = .malayalam
check(AppState(defaults: phoneDefaults).language == .malayalam && AppLanguage.current == .malayalam, "the chosen language is remembered")
phone.language = .english
check(AppState(defaults: phoneDefaults).language == .english && AppLanguage.current == .english, "and can be changed back")

// MARK: The count shared by the iPhone and the Watch

let pd = scratchDefaults("sync-phone"), wd = scratchDefaults("sync-watch")
// Counts kept by the version before sharing carry over.
pd.set(4, forKey: "mtc_live_male")
wd.set(2, forKey: "mtc_watch_live_female")
wd.set(try! JSONEncoder().encode([Round(male: 10, female: 20, timestamp: t0)]), forKey: "mtc_rounds")
let p1 = AppState(defaults: pd), w1 = WatchAppState(defaults: wd)
check(p1.male == 4 && w1.female == 2 && w1.rounds.count == 1, "the earlier version's count carries over")
/// What is sent is JSON, as between the real devices.
func toWatch() { w1.receiveCount(SharedCount.decode(p1.sharedCount.encoded()!)!) }
func toPhone() { p1.receiveCount(SharedCount.decode(w1.sharedCount.encoded()!)!) }
func same(_ m: Int, _ f: Int, _ rounds: Int, _ total: Int, _ name: String) {
    check(p1.male == m && p1.female == f && p1.rounds.count == rounds && p1.grandTotal == total,
          "\(name): phone (got \(p1.male), \(p1.female), \(p1.rounds.count), \(p1.grandTotal))")
    check(w1.male == m && w1.female == f && w1.rounds.count == rounds && w1.grandTotal == total,
          "\(name): watch (got \(w1.male), \(w1.female), \(w1.rounds.count), \(w1.grandTotal))")
    check(p1.sharedCount == w1.sharedCount, "\(name): both hold the same")
}
toWatch(); toPhone()
same(4, 2, 1, 36, "first contact")
w1.male += 1; toPhone()
same(5, 2, 1, 37, "a tap on the watch")
p1.female += 1; p1.male -= 1; toWatch()
same(4, 3, 1, 37, "taps on the phone")
p1.male += 3; w1.male += 2; w1.female += 1; toWatch(); toPhone()
same(9, 4, 1, 43, "taps on both while apart add up")
let oldCopy = p1.sharedCount
check(w1.addRound(), "banked on the watch"); toPhone()
same(0, 0, 2, 43, "a round from the watch")
p1.receiveCount(oldCopy); w1.receiveCount(oldCopy); toPhone()
same(0, 0, 2, 43, "an older copy arriving late changes nothing")
p1.addRound()
check(p1.rounds.count == 2, "no empty round")
p1.male += 2; p1.addRound(); w1.female += 1; toWatch(); toPhone()
same(0, 1, 3, 46, "a tap on the watch while the phone banks is kept")
w1.removeRound(id: w1.rounds[1].id); toPhone(); toWatch()
same(0, 1, 2, 33, "a round removed on the watch")
p1.saveCurrentRecord(); w1.male += 1; toPhone(); toWatch()
same(1, 0, 0, 1, "saving on the phone clears the watch, but not a tap since")
check(p1.records.first?.total == 33, "the record has the count from both")
p1.clearRounds(); w1.clearRounds(); toPhone(); toWatch()
same(0, 0, 0, 0, "cleared on both while apart")
w1.male = 1; toPhone()
same(1, 0, 0, 1, "and counting goes on from zero")
p1.male -= 1; w1.male -= 1; toPhone(); toWatch()
same(0, 0, 0, 0, "the same person taken off twice")
p1.male += 1; toWatch()
same(1, 0, 0, 1, "then one more is one")
let p2 = AppState(defaults: pd), w2 = WatchAppState(defaults: wd)
check(p2.sharedCount == p1.sharedCount && p2.male == 1 && w2.sharedCount == w1.sharedCount, "kept when the apps close")
for i in 0..<(SharedCount.maxRemoved + 30) {
    if i % 2 == 0 { p1.male += 1; p1.addRound() } else { w1.female += 1; _ = w1.addRound() }
    if i % 7 == 0 { p1.clearRounds(); toWatch(); toPhone() }
}
w1.clearRounds(); toPhone(); toWatch(); p1.clearRounds(); toWatch(); toPhone()
same(0, 0, 0, 0, "after many rounds")
check(p1.sharedCount.removed.count == SharedCount.maxRemoved && p1.sharedCount.encoded()!.count < 32 * 1024, "and it stays small enough to send")
check(SharedCount.decode(Data("junk".utf8)) == nil && SharedCount.decode(sent) == nil, "only a count is taken for one")

print("\(passed) passed, \(failures) failed")
exit(failures == 0 ? 0 : 1)
