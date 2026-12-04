import XCTest
@testable import Core_Monitor

@MainActor
final class AppLocaleStoreTests: XCTestCase {
    private let languages = ["en", "de", "zh-Hans"]
    // A fixed name, like the other suites here: macOS keeps an empty plist per
    // suite after removePersistentDomain, so a unique name per run leaves files.
    private let suiteName = "AppLocaleStoreTests"
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    private var ownDomain: [String: Any] {
        defaults.persistentDomain(forName: suiteName) ?? [:]
    }

    private var ownLanguages: [String]? {
        ownDomain[AppLocaleStore.appleLanguagesKey] as? [String]
    }

    private func apply(_ identifier: String) {
        AppLocaleStore.applyLanguagePreference(
            storedIdentifier: identifier,
            defaults: defaults,
            domainName: suiteName,
            availableIdentifiers: languages
        )
    }

    func testChosenLanguageBecomesTheAppLanguage() {
        apply("zh-Hans")

        XCTAssertEqual(ownLanguages, ["zh-Hans"])
        XCTAssertEqual(ownDomain[AppLocaleStore.appliedLanguageKey] as? String, "zh-Hans")
    }

    func testSwitchingLanguagesReplacesTheOverride() {
        apply("de")
        apply("zh-Hans")

        XCTAssertEqual(ownLanguages, ["zh-Hans"])
    }

    func testSystemDefaultRemovesTheLanguageThisAppWrote() {
        apply("zh-Hans")
        apply(AppLocaleStore.systemLocaleValue)

        XCTAssertNil(ownLanguages)
        XCTAssertNil(ownDomain[AppLocaleStore.appliedLanguageKey])
    }

    func testSystemDefaultKeepsAPerAppLanguageFromSystemSettings() {
        defaults.set(["de"], forKey: AppLocaleStore.appleLanguagesKey)

        apply(AppLocaleStore.systemLocaleValue)

        XCTAssertEqual(ownLanguages, ["de"])
    }

    func testSystemDefaultKeepsALanguageChangedInSystemSettingsAfterTheAppSetOne() {
        apply("zh-Hans")
        defaults.set(["de"], forKey: AppLocaleStore.appleLanguagesKey)

        apply(AppLocaleStore.systemLocaleValue)

        XCTAssertEqual(ownLanguages, ["de"])
        XCTAssertNil(ownDomain[AppLocaleStore.appliedLanguageKey])
    }

    func testLanguageTheBundleDoesNotShipCountsAsSystemDefault() {
        apply("zh-Hans")
        apply("xx")

        XCTAssertNil(ownLanguages)
    }

    func testSavedChoiceIsAppliedFromTheSettingsKey() {
        defaults.set("zh-Hans", forKey: AppLocaleStore.localeOverrideKey)

        AppLocaleStore.applyStoredLanguagePreference(
            defaults: defaults,
            domainName: suiteName,
            availableIdentifiers: languages
        )

        XCTAssertEqual(ownLanguages, ["zh-Hans"])
    }

    func testNoSavedChoiceWritesNothing() {
        AppLocaleStore.applyStoredLanguagePreference(
            defaults: defaults,
            domainName: suiteName,
            availableIdentifiers: languages
        )

        XCTAssertTrue(ownDomain.isEmpty)
    }

    func testLocalizationResolutionMatchesTheChosenLanguage() {
        let localizations = ["Base", "en", "de", "zh-Hans"]

        XCTAssertEqual(AppLocaleStore.localization(forPreferences: ["zh-Hans"], localizations: localizations), "zh-Hans")
        XCTAssertEqual(AppLocaleStore.localization(forPreferences: ["zh-Hans-CN", "en"], localizations: localizations), "zh-Hans")
        XCTAssertEqual(AppLocaleStore.localization(forPreferences: ["en-US", "de"], localizations: localizations), "en")
    }

    func testAppShipsSimplifiedChineseSettingsText() throws {
        XCTAssertTrue(AppLocaleStore.availableLocalizationIdentifiers.contains("zh-Hans"))

        let path = try XCTUnwrap(Bundle.main.path(forResource: "zh-Hans", ofType: "lproj"))
        let chinese = try XCTUnwrap(Bundle(path: path))
        let translated = chinese.localizedString(forKey: "System Default", value: nil, table: nil)

        XCTAssertEqual(translated, "系统默认值")
    }
}
