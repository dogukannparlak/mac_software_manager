import Foundation

/// Interface copy, kept apart from the guide's article text.
enum UIStrings {

    // MARK: - Menu bar

    static let everythingUpToDate = Localized("Everything is up to date", "Her şey güncel")
    static let updatesWaitingFormat = Localized("%d updates waiting", "%d güncelleme bekliyor")
    static let nothingPending = Localized("Nothing pending right now.", "Şu an bekleyen bir şey yok.")
    static let neverChecked = Localized("Not checked yet", "Henüz kontrol edilmedi")
    static let checkingForUpdates = Localized("Checking for updates…", "Güncellemeler denetleniyor…")
    static let updateQueryFailed = Localized("Some updates could not be checked", "Bazı güncellemeler denetlenemedi")
    static let updateCacheUsed = Localized("Showing results from the last successful check.", "Son başarılı denetimin sonuçları gösteriliyor.")
    static let lastCheckedFormat = Localized("Last checked %@", "Son kontrol %@")

    static let toolkitNotFound = Localized("Toolkit not found", "Araç bulunamadı")
    static let toolkitNotFoundDetail = Localized(
        "The update_system script could not be located. Point at it under Settings › Advanced.",
        "update_system betiği bulunamadı. Ayarlar › Gelişmiş bölümünden yerini gösterin."
    )

    static let updateEverything = Localized("Update Everything", "Hepsini Güncelle")
    /// Menu bar row that opens the native "Pending Updates" flyout menu -
    /// "%d" is the pending count.
    static let pendingUpdatesFormat = Localized("Pending Updates (%d)", "Bekleyen Güncellemeler (%d)")
    /// Row at the bottom of that flyout - jumps to the full app window
    /// (sidebar, Installed Apps, History, Settings, ...) for anyone who
    /// wants more than the quick list.
    static let openFullApp = Localized("Open Full App", "Tüm Uygulamayı Aç")
    /// Cancel button on the progress banner, and its confirmation dialog -
    /// only shown for a headless run, where there is a real process to stop.
    static let cancelUpdate = Localized("Cancel", "İptal Et")
    static let cancelUpdateConfirmTitle = Localized("Cancel this update?", "Bu güncelleme iptal edilsin mi?")
    static let cancelUpdateConfirmMessage = Localized(
        "Stopping now may leave a package partially installed. You can update it again afterward.",
        "Şimdi durdurmak bir paketi yarım kurulmuş halde bırakabilir. Daha sonra tekrar güncelleyebilirsiniz."
    )
    static let cancelUpdateConfirmAction = Localized("Cancel Update", "Güncellemeyi İptal Et")
    static let cancelUpdateKeepGoing = Localized("Keep Going", "Devam Et")

    static let maxConcurrentUpdates = Localized("Simultaneous Updates", "Aynı Anda Yapılabilecek Güncelleme Sayısı")
    static let maxConcurrentUpdatesHelp = Localized(
        "How many background updates can run at once. Anything started beyond this is queued and starts automatically once a slot frees up.",
        """
        Arka planda aynı anda kaç güncellemenin çalışabileceği. Bunun ötesinde başlatılanlar kuyruğa alınır ve bir yuva \
        boşaldığında otomatik başlar.
        """
    )
    /// Per-row status while a single-item update is waiting for a free slot.
    static let queuedRowStatus = Localized("Queued", "Sırada")
    static let pauseQueue = Localized("Pause Queue", "Kuyruğu Duraklat")
    static let resumeQueue = Localized("Resume Queue", "Kuyruğu Sürdür")
    static let queuePausedFormat = Localized("Queue paused · %d waiting", "Kuyruk duraklatıldı · %d bekliyor")
    static let queueWaitingFormat = Localized("%d updates queued", "%d güncelleme sırada")
    static let retryUpdate = Localized("Retry", "Yeniden Dene")
    static let sourceHomebrew = Localized("Homebrew", "Homebrew")
    static let sourceAppStore = Localized("App Store", "App Store")
    static let sourceDirectApps = Localized("Direct Apps", "Doğrudan Uygulamalar")
    static let sourceOtherPackages = Localized("Other Tools", "Diğer Araçlar")
    static let scanFailedShort = Localized("failed", "hata")
    static let scanNeverShort = Localized("not checked", "kontrol yok")
    static let fixConflict = Localized("Fix Conflict…", "Çakışmayı Çöz…")
    static let conflictSheetTitle = Localized("Existing App Conflict", "Mevcut Uygulama Çakışması")
    static let conflictSheetMessageFormat = Localized(
        "Homebrew stopped updating %@ because another copy already exists at:",
        "Homebrew %@ güncellemesini durdurdu çünkü şu konumda zaten bir kopya var:"
    )
    static let conflictBackupAndReinstall = Localized(
        "Back Up & Reinstall (--force)",
        "Yedekle ve Yeniden Kur (--force)"
    )
    static let conflictBackupHelp = Localized(
        "Moves the existing app to a safe backup folder first and restores it automatically if reinstall fails.",
        "Mevcut uygulamayı önce güvenli yedek klasörüne taşır; yeniden kurulum başarısız olursa otomatik geri yükler."
    )
    static let snoozeThisVersionFormat = Localized(
        "Skip version %@",
        "%@ sürümünü ertele"
    )
    static let snoozedVersionsTitle = Localized("Skipped versions", "Ertelenmiş sürümler")
    static let noSnoozedVersions = Localized(
        "Versions you skip reappear automatically when a newer release arrives.",
        "Ertelediğiniz sürümler daha yeni bir sürüm yayınlandığında otomatik geri gelir."
    )
    static let updateSelectedFormat = Localized("Update Selected (%d)", "Seçilenleri Güncelle (%d)")
    static let clearSelection = Localized("Clear", "Temizle")
    static let selectForUpdate = Localized("Select for update", "Güncelleme için seç")
    static let previewTitle = Localized("Update Preview", "Güncelleme Önizlemesi")
    static let previewWillUpdateFormat = Localized("Will update (%d)", "Güncellenecek (%d)")
    static let previewSkippedFormat = Localized("Will be skipped (%d)", "Atlanacak (%d)")
    static let previewSudoNote = Localized(
        "Some Homebrew casks may request administrator privileges or open a Terminal window during upgrade.",
        "Bazı Homebrew cask paketleri yükseltme sırasında yönetici parolası veya Terminal penceresi isteyebilir."
    )
    static let previewStartFormat = Localized("Start Updates (%d)", "Güncellemeleri Başlat (%d)")
    static let refreshNow = Localized("Refresh Now", "Şimdi Yenile")
    static let openGuide = Localized("Open App", "Uygulamayı Aç")
    static let settings = Localized("Settings…", "Ayarlar…")
    static let quit = Localized("Quit", "Çık")

    // MARK: - Settings tabs

    static let tabGeneral = Localized("General", "Genel")
    static let tabUpdates = Localized("Updates", "Güncellemeler")
    static let tabMigrate = Localized("Move to Homebrew", "Homebrew'e Taşı")
    static let tabIgnored = Localized("Ignored", "Yoksayılanlar")
    static let tabAdvanced = Localized("Advanced", "Gelişmiş")

    // MARK: - General tab

    static let language = Localized("Language", "Dil")
    static let sectionRunning = Localized("Running updates", "Güncellemeleri çalıştırma")
    static let terminal = Localized("Terminal", "Terminal")
    static let terminalHelp = Localized(
        "Updates run in a visible terminal window so you can follow every step and stop if needed.",
        "Güncellemeler görünür bir terminal penceresinde çalışır; her adımı izleyebilir, gerekirse durdurabilirsiniz."
    )

    static let checkInterval = Localized("Check every", "Kontrol sıklığı")

    // MARK: - Updates tab

    static let appStoreUpdates = Localized("Include App Store apps", "App Store uygulamalarını dahil et")
    static let appStoreHelp = Localized(
        "Turn this off to manage App Store applications yourself.",
        "App Store uygulamalarını kendiniz yönetmek isterseniz kapatın."
    )

    static let cleanup = Localized("Clean up after updating", "Güncelleme sonrası temizlik")
    static let cleanupHelp = Localized(
        "Removes old versions and cached downloads. Frees disk space, but makes going back to a previous version harder.",
        "Eski sürümleri ve indirme önbelleğini siler. Yer kazandırır ama önceki sürüme dönmeyi zorlaştırır."
    )

    static let autoInstall = Localized(
        "Install self-updating apps automatically",
        "Kendi kendini güncelleyen uygulamaları kur"
    )
    static let autoInstallHelp = Localized(
        "Adds an Install option for apps with a direct download. Off by default, because it replaces a running application.",
        "Doğrudan indirmesi olan uygulamalar için Kur seçeneği ekler. Çalışan bir uygulamayı değiştirdiği için varsayılan kapalıdır."
    )
    static let autoInstallWarning = Localized(
        "Every install still verifies the developer identity, the signature and Gatekeeper before anything is replaced.",
        "Her kurulum, bir şey değiştirilmeden önce geliştirici kimliğini, imzayı ve Gatekeeper'ı yine de doğrular."
    )

    static let sectionToolkit = Localized("Toolkit updates", "Araç güncellemeleri")
    static let channelHelp = Localized(
        "Beta receives changes earlier and is less tested.",
        "Beta değişiklikleri daha erken alır ve daha az test edilmiştir."
    )

    // MARK: - Ignored tab

    static let noIgnoredApps = Localized("Nothing is ignored", "Yoksayılan bir şey yok")
    static let noIgnoredAppsDetail = Localized(
        "Applications you hide from the update list will appear here.",
        "Güncelleme listesinden gizlediğiniz uygulamalar burada görünür."
    )
    static let restore = Localized("Restore", "Geri al")

    // MARK: - Advanced tab

    static let sectionEngine = Localized("Engine", "Motor")
    static let notFound = Localized("Not found", "Bulunamadı")
    static let locateAgain = Localized("Locate Again", "Yeniden Ara")
    static let chooseManually = Localized("Choose…", "Seç…")
    static let chooseScriptPrompt = Localized(
        "Select the update_system script",
        "update_system betiğini seçin"
    )
    static let engineHelp = Localized(
        "The shell script that talks to Homebrew, the App Store and update feeds. This app reads what it produces and asks it to do the work.",
        "Homebrew, App Store ve güncelleme kaynaklarıyla konuşan kabuk betiği. Bu uygulama onun ürettiğini okur ve işi ona yaptırır."
    )

    static let sectionFiles = Localized("Configuration files", "Yapılandırma dosyaları")
    static let revealSupportFolder = Localized("Reveal support folder in Finder", "Destek klasörünü Finder'da göster")

    // MARK: - Developer

    /// The only strings the Debug page contributes to `UIStrings`, and the
    /// reason they are here rather than as literals: these two are how
    /// somebody who is *not* a developer would meet the page - a section in
    /// their sidebar and a switch in their settings - so they get the same
    /// treatment every other user-facing string does. Everything inside the
    /// page itself is an English literal; see the header of `DebugView.swift`
    /// for why.
    static let sidebarDeveloperSection = Localized("Developer", "Geliştirici")
    static let navDebug = Localized("Debug", "Hata Ayıklama")
    static let debugMode = Localized("Show the Debug page", "Hata Ayıklama sayfasını göster")
    static let debugModeHelp = Localized(
        "Adds a Developer section to the sidebar with tools for testing the app by hand. Some of them run real updates.",
        "Kenar çubuğuna, uygulamayı elle test etmeye yarayan araçların bulunduğu bir Geliştirici bölümü ekler. Bazıları gerçek güncelleme çalıştırır."
    )

    // MARK: - Sidebar

    static let sidebarStatus = Localized("Status", "Durum")

    // MARK: - Updates page

    static let navUpdates = Localized("Updates", "Güncellemeler")

    // MARK: - Installed applications page

    static let navInstalled = Localized("Installed Apps", "Yüklü Uygulamalar")
    static let installedAppsSummaryFormat = Localized("%d applications", "%d uygulama")
    static let applications = Localized("Applications", "Uygulamalar")
    static let searchApps = Localized("Search applications", "Uygulama ara")
    static let filterAll = Localized("All", "Tümü")
    static let noMatches = Localized("Nothing matches that search.", "Aramaya uyan bir şey yok.")
    static let scanning = Localized("Scanning applications…", "Uygulamalar taranıyor…")
    static let revealInFinder = Localized("Reveal in Finder", "Finder'da göster")
    static let pinned = Localized("Pinned to this version", "Bu sürüme sabitlenmiş")
}

extension UIStrings {
    static let updateThis = Localized("Update", "Güncelle")
    static let dryRun = Localized("Dry run (no changes)", "Kuru çalıştırma (değişiklik yok)")
    static let ignoreThis = Localized("Ignore this app", "Bu uygulamayı yoksay")
    /// Per-row outcome, shown in place of the Update button once a single-item
    /// run finishes - the App Store-style "Updated"/"Update failed" state.
    static let updatedRowStatus = Localized("Updated", "Güncellendi")
    static let updateFailedRowStatus = Localized("Update failed", "Güncelleme başarısız")
}

// MARK: - Failed actions

/// Copy for `ToolkitController.ActionFailure` - the actions that have no
/// progress banner and no row of their own to fail on, and so used to fail
/// with nothing said at all. The headline is the app's own wording and is
/// translated; the detail underneath is whatever brew/mas/the script printed
/// and is shown exactly as it came.
extension UIStrings {
    static let actionFailedRefresh = Localized(
        "Could not refresh the update list",
        "Güncelleme listesi yenilenemedi"
    )
    static let actionFailedHomebrewCheck = Localized(
        "Could not check Homebrew",
        "Homebrew kontrol edilemedi"
    )
    static let actionFailedStartRun = Localized(
        "Could not start the update",
        "Güncelleme başlatılamadı"
    )
    /// "%@" is the package or application name.
    static let actionFailedUpdateItemFormat = Localized("Could not update %@", "%@ güncellenemedi")
    static let actionFailedHideItemFormat = Localized("Could not ignore %@", "%@ yoksayılamadı")
    static let actionFailedUnhideItemFormat = Localized(
        "Could not stop ignoring %@",
        "%@ için yoksayma kaldırılamadı"
    )
    static let actionFailedToolkitUpdateCheck = Localized(
        "Could not check for toolkit updates",
        "Araç güncellemesi denetlenemedi"
    )
    /// Stands in for the detail line when the run ended without printing
    /// anything and without a bad exit status - see `Reason.noOutput`.
    static let actionFailedNoReason = Localized(
        "The toolkit gave no reason. The package is still listed as outdated.",
        "Araç bir neden bildirmedi. Paket hâlâ güncel değil olarak listeleniyor."
    )
    /// Why a package that downloaded fine still could not be installed, in
    /// terms a user can act on: it is a password prompt with nowhere to
    /// appear, not a broken package. See `ActionFailure.Reason.needsTerminal`.
    static let updateNeedsTerminalDetail = Localized(
        """
        Homebrew has to remove the old version before installing the new one, \
        and for this package that needs administrator rights. It cannot ask \
        for your password from here, so the update has to be run in a \
        Terminal window where you can type it.
        """,
        """
        Homebrew yeni sürümü kurmadan önce eskisini kaldırmak zorunda ve bu \
        paket için bunun yönetici izni gerekiyor. Parolanı buradan \
        soramadığı için güncellemenin, parolanı yazabileceğin bir Terminal \
        penceresinde çalıştırılması gerekiyor.
        """
    )
    /// The banner's button for the failure above.
    static let updateInTerminal = Localized("Update in Terminal", "Terminal'de Güncelle")
    static let autoOpenTerminal = Localized(
        "Open Terminal automatically when a password is needed",
        "Parola gerektiğinde Terminal'i kendiliğinden aç"
    )
    static let autoOpenTerminalHelp = Localized(
        """
        A few packages cannot be updated without administrator rights, and a \
        background update has nowhere to ask for your password. With this on, \
        those are reopened in a terminal window right away instead of waiting \
        behind a button.
        """,
        """
        Birkaç paket yönetici izni olmadan güncellenemiyor ve arka planda \
        çalışan bir güncellemenin parolanı soracağı bir yer yok. Bu açıkken \
        böyle güncellemeler bir butonun arkasında beklemek yerine doğrudan \
        bir terminal penceresinde yeniden başlatılır.
        """
    )
    static let actionFailedMigrateScan = Localized(
        "Could not scan for apps to move",
        "Taşınabilecek uygulamalar taranamadı"
    )
    static let actionFailedMigrateItemFormat = Localized(
        "Could not move %@ to Homebrew",
        "%@ Homebrew'e taşınamadı"
    )
    /// The engine printed this and exited 1 because a cache refresh already
    /// holds the lock the scan needs. Nothing is broken, so the wording says
    /// what to do rather than what went wrong.
    static let migrateScanBusyDetail = Localized(
        "A cache refresh is running right now. Try the scan again in a moment.",
        "Şu anda bir önbellek yenilemesi çalışıyor. Taramayı birazdan tekrar deneyin."
    )
    static let actionFailedEngineOutdated = Localized(
        "The installed update engine is out of date",
        "Kurulu güncelleme motoru eski"
    )
    /// Shown when the engine that ran filed no contract record at all, which
    /// is what every engine older than the contract does - see
    /// `EngineContract`. The point of the sentence is that the status on the
    /// row was guessed, so a user who just watched an update succeed knows
    /// why the app disagrees.
    static let engineContractMissingDetail = Localized(
        """
        The engine that ran is older than this app expects and cannot report \
        what happened to an item, so the status shown was worked out from the \
        outdated list and may be wrong. Reinstall the engine with setup_mac.sh.
        """,
        """
        Çalışan motor bu uygulamanın beklediğinden eski ve bir öğeye ne \
        olduğunu bildiremiyor; bu yüzden gösterilen durum güncel olmayanlar \
        listesinden çıkarıldı ve yanlış olabilir. Motoru setup_mac.sh ile \
        yeniden kurun.
        """
    )
    /// "%1$d" is what the engine declared, "%2$d" what this app needs.
    static let engineContractTooOldFormat = Localized(
        """
        The installed engine supports contract v%1$d, but this app needs \
        v%2$d. Some of what it reports cannot be read. Reinstall the engine \
        with setup_mac.sh.
        """,
        """
        Kurulu motor v%1$d sözleşmesini destekliyor, bu uygulama ise v%2$d \
        gerektiriyor. Bildirdiklerinin bir kısmı okunamıyor. Motoru \
        setup_mac.sh ile yeniden kurun.
        """
    )
    static let actionFailedItemGone = Localized(
        "That package is no longer in the update list. Refresh and try again.",
        "Bu paket artık güncelleme listesinde yok. Yenileyip tekrar deneyin."
    )
    /// The banner's toggle for whatever brew/mas printed.
    static let failureDetails = Localized("Details", "Ayrıntılar")
    static let copyDetails = Localized("Copy", "Kopyala")
    static let dismissFailure = Localized("Dismiss", "Kapat")
}
