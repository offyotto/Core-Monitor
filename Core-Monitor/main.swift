import AppKit

if #available(macOS 13.0, *) {
    MainActor.assumeIsolated {
        // Bundle picks its localization at the first string lookup and keeps it, so
        // the in-app language must be in AppleLanguages before NSApplicationMain.
        // Unit tests skip it so they never write the user's real preferences.
        if AppRuntimeContext.isRunningUnitTests() == false {
            AppLocaleStore.prepareLanguageForLaunch()
        }
    }
    let coreMonitorAppDelegate = MainActor.assumeIsolated { CoreMonitorApplicationDelegate() }
    let application = NSApplication.shared
    MainActor.assumeIsolated {
        application.delegate = coreMonitorAppDelegate
    }
    _ = NSApplicationMain(CommandLine.argc, CommandLine.unsafeArgv)
} else {
    fatalError("Core Monitor requires macOS 13.0 or newer.")
}
