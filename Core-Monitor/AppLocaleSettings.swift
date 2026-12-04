import AppKit
import Foundation
import OSLog
import SwiftUI

enum AppLocaleStore {
    nonisolated static let localeOverrideKey = "coremonitor.localeOverride"
    nonisolated static let systemLocaleValue = "__system__"

    /// Foundation picks the app's localization from this key. macOS stores a per-app
    /// language from System Settings > General > Language & Region in the app's own
    /// domain under the same key, so writing it there is the supported way to switch.
    nonisolated static let appleLanguagesKey = "AppleLanguages"

    /// The language this app last wrote to `AppleLanguages`. Choosing System Default
    /// removes only that value, never a per-app language set in System Settings.
    nonisolated static let appliedLanguageKey = "coremonitor.appliedAppleLanguage"

    private nonisolated static let englishReferenceLocale = Locale(identifier: "en")

    /// The localization the running process resolved at launch. Bundle caches its
    /// choice at the first string lookup, so a later change needs a relaunch.
    private(set) static var launchLocalization: String?

    nonisolated static var currentLocale: Locale {
        locale(forStoredIdentifier: UserDefaults.standard.string(forKey: localeOverrideKey) ?? systemLocaleValue)
    }

    nonisolated static func locale(forStoredIdentifier storedIdentifier: String) -> Locale {
        guard storedIdentifier.isEmpty == false, storedIdentifier != systemLocaleValue else {
            return .autoupdatingCurrent
        }
        return Locale(identifier: storedIdentifier)
    }

    /// The bundle's languages in no particular order. Cheap enough to call before
    /// NSApplicationMain: it lists the .lproj folders and does no display-name work.
    nonisolated static var availableLocalizationIdentifiers: [String] {
        Bundle.main.localizations.filter { $0 != "Base" }
    }

    nonisolated static var supportedLocaleIdentifiers: [String] {
        availableLocalizationIdentifiers
            .sorted { lhs, rhs in
                if lhs == "en" { return true }
                if rhs == "en" { return false }

                let lhsName = englishDisplayName(for: lhs)
                let rhsName = englishDisplayName(for: rhs)
                let comparison = lhsName.localizedCaseInsensitiveCompare(rhsName)
                if comparison == .orderedSame {
                    return lhs < rhs
                }
                return comparison == .orderedAscending
            }
    }

    nonisolated static func optionLabel(for identifier: String) -> String {
        let english = englishDisplayName(for: identifier)
        let native = nativeDisplayName(for: identifier)

        if native.localizedCaseInsensitiveCompare(english) == .orderedSame {
            return "\(english) (\(identifier))"
        }
        return "\(english) • \(native)"
    }

    nonisolated static func selectionSummary(for storedIdentifier: String) -> String {
        guard storedIdentifier != systemLocaleValue else {
            let currentIdentifier = Locale.autoupdatingCurrent.identifier
            return "System Default • \(englishDisplayName(for: currentIdentifier))"
        }
        return optionLabel(for: storedIdentifier)
    }

    nonisolated static func englishDisplayName(for identifier: String) -> String {
        displayName(for: identifier, locale: englishReferenceLocale)
    }

    nonisolated static func nativeDisplayName(for identifier: String) -> String {
        displayName(for: identifier, locale: Locale(identifier: identifier))
    }

    private nonisolated static func displayName(for identifier: String, locale: Locale) -> String {
        locale.localizedString(forIdentifier: identifier)
            ?? locale.localizedString(forLanguageCode: identifier)
            ?? identifier
    }

    // MARK: - App language

    /// Mirrors the picker choice into the app's `AppleLanguages`. The SwiftUI locale
    /// environment only changes formatting, so without this the picker never changed
    /// the app's text. An identifier the bundle does not ship counts as System Default.
    nonisolated static func applyLanguagePreference(
        storedIdentifier: String,
        defaults: UserDefaults = .standard,
        domainName: String? = Bundle.main.bundleIdentifier,
        availableIdentifiers: [String] = availableLocalizationIdentifiers
    ) {
        if availableIdentifiers.contains(storedIdentifier) {
            defaults.set([storedIdentifier], forKey: appleLanguagesKey)
            defaults.set(storedIdentifier, forKey: appliedLanguageKey)
            return
        }

        guard let appliedLanguage = defaults.string(forKey: appliedLanguageKey) else { return }
        // Read the app's own domain: `stringArray(forKey:)` also searches the
        // global and argument domains and would report the system list instead.
        let ownLanguages = domainName.flatMap {
            defaults.persistentDomain(forName: $0)?[appleLanguagesKey] as? [String]
        }
        if ownLanguages == [appliedLanguage] {
            defaults.removeObject(forKey: appleLanguagesKey)
        }
        defaults.removeObject(forKey: appliedLanguageKey)
    }

    nonisolated static func applyStoredLanguagePreference(
        defaults: UserDefaults = .standard,
        domainName: String? = Bundle.main.bundleIdentifier,
        availableIdentifiers: [String] = availableLocalizationIdentifiers
    ) {
        applyLanguagePreference(
            storedIdentifier: defaults.string(forKey: localeOverrideKey) ?? systemLocaleValue,
            defaults: defaults,
            domainName: domainName,
            availableIdentifiers: availableIdentifiers
        )
    }

    /// Runs from main.swift before NSApplicationMain, ahead of the first string
    /// lookup, so a saved choice takes effect at launch.
    static func prepareLanguageForLaunch(defaults: UserDefaults = .standard) {
        applyStoredLanguagePreference(defaults: defaults)
        launchLocalization = localization(forPreferences: defaults.stringArray(forKey: appleLanguagesKey))
    }

    nonisolated static func localization(
        forPreferences preferences: [String]?,
        localizations: [String] = Bundle.main.localizations
    ) -> String? {
        Bundle.preferredLocalizations(from: localizations, forPreferences: preferences).first
    }

    /// True when the next launch would resolve a different localization than this
    /// one did. Both sides use the same resolution, so an unchanged choice never
    /// asks for a relaunch.
    static func languageChangeNeedsRelaunch(defaults: UserDefaults = .standard) -> Bool {
        guard let launchLocalization,
              let nextLocalization = localization(forPreferences: defaults.stringArray(forKey: appleLanguagesKey))
        else {
            return false
        }
        return nextLocalization != launchLocalization
    }
}

enum AppRelauncher {
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "CoreTools.Core-Monitor", category: "Relaunch")

    /// Quits and opens the app again. A detached shell waits for this process to
    /// exit first, because opening the bundle while it still runs would only
    /// reactivate this instance. The wait stops after 30 seconds, so a quit that is
    /// cancelled never turns into a surprise launch later.
    static func relaunch() {
        let bundlePath = Bundle.main.bundlePath
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        // The pid and path go in as positional arguments, so the path needs no quoting.
        process.arguments = [
            "-c",
            """
            i=0
            while kill -0 "$1" 2>/dev/null; do
              i=$((i + 1))
              [ "$i" -gt 150 ] && exit 0
              sleep 0.2
            done
            exec /usr/bin/open "$2"
            """,
            "core-monitor-relaunch",
            String(ProcessInfo.processInfo.processIdentifier),
            bundlePath
        ]

        do {
            try process.run()
        } catch {
            logger.error("Could not start the relaunch helper: \(error.localizedDescription, privacy: .public)")
            return
        }
        NSApp.terminate(nil)
    }
}

struct DashboardRootView: View {
    @AppStorage(AppLocaleStore.localeOverrideKey) private var localeOverrideIdentifier = AppLocaleStore.systemLocaleValue

    let systemMonitor: SystemMonitor
    let fanController: FanController
    let startupManager: StartupManager

    var body: some View {
        MainWindowView(
            systemMonitor: systemMonitor,
            fanController: fanController,
            startupManager: startupManager
        )
        .environment(\.locale, AppLocaleStore.locale(forStoredIdentifier: localeOverrideIdentifier))
    }
}
