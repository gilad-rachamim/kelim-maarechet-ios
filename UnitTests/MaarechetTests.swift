import XCTest
@testable import Maarechet

@MainActor
final class MaarechetTests: XCTestCase {
    override func setUp() async throws { UserDefaults.standard.removeObject(forKey: "maarechet") }
    override func tearDown() async throws { UserDefaults.standard.removeObject(forKey: "maarechet") }

    func testStoreRequirements() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertFalse((info["CFBundleDisplayName"] as? String ?? "").isEmpty)
        // אפל דוחה העלאה בלי ארבעת הכיוונים
        XCTAssertEqual((info["UISupportedInterfaceOrientations"] as? [String])?.count, 4)
    }

    func testLessonsSkipEmptyAndKeepNumbers() {
        var s = Sheet()
        s.cells = ["0_0": "חשבון", "2_0": " תורה ", "1_0": "  ", "9_0": "מעבר למספר השיעורים"]
        s.hours = [2: "10:00"]
        let list = s.lessons(0)
        XCTAssertEqual(list.map(\.n), [1, 3])
        XCTAssertEqual(list.map(\.subject), ["חשבון", "תורה"])
        XCTAssertEqual(list.map(\.hour), ["", "10:00"])
        s.friday = false
        s.cells["0_5"] = "ספורט"
        XCTAssertTrue(s.lessons(5).isEmpty, "friday off")
    }

    func testShareText() {
        let store = Store()
        store.sheet.name = "נועם"
        store.sheet.cells = ["0_0": "חשבון", "1_1": "תורה"]
        store.sheet.hours = [0: "8:00"]
        XCTAssertEqual(store.shareText(days: Array(0..<6)),
                       "🗓️ נועם\n\nיום ראשון:\n1. חשבון (8:00)\n\nיום שני:\n2. תורה\n\nhttps://hakelim.com/kelim/hadpasa/maarechet-shaot/")
    }

    func testEightSheetsMaxAndLastOneStays() {
        let store = Store()
        for _ in 0..<12 { store.addSheet() }
        XCTAssertEqual(store.data.sheets.count, 8)
        XCTAssertEqual(store.data.current, 7)
        for _ in 0..<12 { store.deleteCurrent() }
        XCTAssertEqual(store.data.sheets.count, 1)
    }

    func testSavedAndLoaded() {
        let store = Store()
        store.sheet.cells["0_0"] = "מדעים"
        store.addSheet()
        store.sheet.name = "תמר"
        store.setMarker(4, for: "מדעים")
        let again = Store()
        XCTAssertEqual(again.data.sheets.map(\.name), ["", "תמר"])
        XCTAssertEqual(again.data.sheets[0].cells["0_0"], "מדעים")
        XCTAssertEqual(again.color("מדעים"), Marker.colors[4])
    }

    func testMarkerForSubjectTypedWithSpace() {
        let store = Store()
        store.sheet.cells["0_0"] = "פיזיקה "
        store.setMarker(3, for: "פיזיקה ")
        XCTAssertEqual(store.color(store.sheet.text(0, 0)), Marker.colors[3])
    }

    func testDamagedSaveStartsClean() {
        UserDefaults.standard.set(Data("not json".utf8), forKey: "maarechet")
        XCTAssertEqual(Store().data.sheets.count, 1)
    }
}
