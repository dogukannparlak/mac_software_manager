import Foundation

// MARK: - History, About, login item

extension UIStrings {
    static let navHistory = Localized("History", "Geçmiş")
    static let last7Days = Localized("Last 7 days", "Son 7 gün")
    static let last30Days = Localized("Last 30 days", "Son 30 gün")
    static let historySucceededFormat = Localized("%d updated", "%d güncellendi")
    static let historyFailedFormat = Localized("%d failed", "%d başarısız")
    static let failedBadge = Localized("FAILED", "BAŞARISIZ")
    static let migratedBadge = Localized("MOVED TO HOMEBREW", "HOMEBREW'E TAŞINDI")
    /// `ItemRunResult.Reason.commandFailed` has no `label` of its own - that
    /// text is filled in by the live failure banner from the run's stderr.
    /// The history log keeps no stderr, so the most common failure token
    /// falls back to this generic line there instead.
    static let historyCommandFailed = Localized(
        "The update command exited with an error.",
        "Güncelleme komutu hata ile sonuçlandı."
    )
    static let historyEmpty = Localized("No updates recorded yet", "Henüz kayıtlı güncelleme yok")
    static let historyEmptyDetail = Localized(
        "Once you install updates they are listed here, including the ones that failed.",
        "Güncelleme yaptıkça burada listelenir — başarısız olanlar dahil."
    )

    static let tabAbout = Localized("About", "Hakkında")
    static let appVersionLabel = Localized("App version", "Uygulama sürümü")
    static let toolkitVersionLabel = Localized("Toolkit version", "Araç sürümü")
    static let checkForToolkitUpdate = Localized("Check for Updates", "Güncelleme Denetle")
    static let toolkitUpdateAvailable = Localized(
        "A new version of the toolkit is available",
        "Aracın yeni sürümü mevcut"
    )
    static let installToolkitUpdate = Localized("Install Update", "Güncellemeyi Kur")
    static let toolkitUpdateHelp = Localized(
        "The download is verified against the published checksum on both mirrors before it replaces anything.",
        "İndirilen dosya, bir şey değiştirilmeden önce her iki yansıdaki yayınlanmış kontrol toplamıyla doğrulanır."
    )
    static let visitProject = Localized("Project page", "Proje sayfası")
    static let visitMirror = Localized("Mirror", "Yansı")
    static let mirrorNotConfigured = Localized(
        "No Codeberg mirror configured. Downloads are verified against GitHub only.",
        "Codeberg yansısı yapılandırılmamış. İndirmeler yalnızca GitHub'a karşı doğrulanıyor."
    )

    static let launchAtLogin = Localized("Open at login", "Girişte aç")
    static let launchAtLoginHelp = Localized(
        "Starts this app when you log in, so the menu bar item is always there.",
        "Girişte bu uygulamayı başlatır, böylece menü çubuğu simgesi hep orada olur."
    )
    static let launchAtLoginBlocked = Localized(
        "macOS needs your approval in System Settings › General › Login Items.",
        "macOS'in onayınıza ihtiyacı var: Sistem Ayarları › Genel › Giriş Öğeleri."
    )
    static let openLoginItems = Localized("Open Login Items", "Giriş Öğelerini Aç")

    static let configWarnings = Localized("Configuration warnings", "Yapılandırma uyarıları")
    static let ignoreApp = Localized("Ignore", "Yoksay")
    static let unignoreApp = Localized("Stop ignoring", "Yoksaymayı bırak")
    static let pinFormula = Localized("Pin to this version", "Bu sürüme sabitle")
    static let unpinFormula = Localized("Unpin", "Sabitlemeyi kaldır")
}

extension UIStrings {
    static let showToolsFormat = Localized(
        "Command line tools (%d)",
        "Komut satırı araçları (%d)"
    )
    static let navCLITools = Localized("CLI Tools", "Komut Satırı Araçları")
    static let cliToolsSummaryFormat = Localized(
        "%d command line tools from Homebrew",
        "Homebrew üzerinden %d komut satırı aracı"
    )
    static let searchCLITools = Localized("Search CLI tools", "Komut satırı aracı ara")
}

extension UIStrings {
    static let hideDockIcon = Localized(
        "Menu bar only (hide Dock icon)",
        "Sadece menü çubuğu (Dock simgesini gizle)"
    )
    static let hideDockIconHelp = Localized(
        "Removes the Dock icon and the app menu. Settings, the guide and Quit stay in the menu bar panel.",
        "Dock simgesini ve uygulama menüsünü kaldırır. Ayarlar, rehber ve Çık menü çubuğu panelinde kalır."
    )
}

// MARK: - Settings pages moved into the main window

extension UIStrings {
    static let sidebarSettingsSection = Localized("Settings", "Ayarlar")

    static let generalIntro = Localized(
        "Language, where updates run, and how often they are checked.",
        "Dil, güncellemelerin nerede çalışacağı ve ne sıklıkla kontrol edileceği."
    )
    static let updatesIntro = Localized(
        "What gets updated and how the toolkit updates itself.",
        "Nelerin güncelleneceği ve aracın kendini nasıl güncelleyeceği."
    )
    static let ignoredIntro = Localized(
        "Applications hidden from the update list.",
        "Güncelleme listesinden gizlenen uygulamalar."
    )
    static let advancedIntro = Localized(
        "The engine script, cached data and where everything is stored.",
        "Motor betiği, önbelleğe alınan veri ve her şeyin saklandığı yer."
    )
    static let notInstalled = Localized("not installed", "kurulu değil")

    static let navTracked = Localized("Tracked Apps", "Takip Edilen Uygulamalar")
    static let trackedIntro = Localized(
        "Tell the toolkit how to check a specific application. Apps without a rule are detected automatically.",
        "Belirli bir uygulamanın nasıl kontrol edileceğini belirtin. Kuralı olmayanlar otomatik algılanır."
    )
    static let trackedEmpty = Localized("No rules yet", "Henüz kural yok")
    static let trackedEmptyDetail = Localized(
        "Every application is detected automatically. Add a rule only when the automatic guess is wrong.",
        "Tüm uygulamalar otomatik algılanıyor. Yalnızca otomatik tahmin yanlışsa kural ekleyin."
    )
    static let trackedAutoNote = Localized(
        "Apps without a rule are detected automatically",
        "Kuralı olmayanlar otomatik algılanır"
    )
    static let addRule = Localized("Add Rule", "Kural Ekle")
    static let removeRule = Localized("Remove", "Kaldır")
    static let method = Localized("Method", "Yöntem")
    static let choosePlaceholder = Localized("Choose…", "Seçin…")
    static let cancel = Localized("Cancel", "Vazgeç")
    static let add = Localized("Add", "Ekle")

    static let navTokenMap = Localized("Name Mapping", "İsim Eşlemesi")
    static let tokenMapIntro = Localized(
        "Some Homebrew names cannot be guessed from the application name. Map them here.",
        "Bazı Homebrew adları uygulama adından tahmin edilemez. Burada eşleyin."
    )
    static let tokenMapEmpty = Localized("No mappings yet", "Henüz eşleme yok")
    static let tokenMapEmptyDetail = Localized(
        "Add one when an app is not recognised as Homebrew-managed — \"lghub\" is the cask \"logitech-g-hub\", for instance.",
        "Bir uygulama Homebrew yönetiminde görünmüyorsa ekleyin — örneğin \"lghub\" aslında \"logitech-g-hub\" cask'i."
    )
    static let addMapping = Localized("Add Mapping", "Eşleme Ekle")
    static let caskToken = Localized("Cask token", "Cask adı")

    static let sectionCache = Localized("Cached data", "Önbellek")
    static let cacheSize = Localized("Size on disk", "Diskteki boyut")
    static let clearCache = Localized("Clear Cache", "Önbelleği Temizle")
    static let cacheCleared = Localized("Cleared", "Temizlendi")
    static let cacheHelp = Localized(
        "The menu reads this instead of querying Homebrew every time. Safe to clear; it is rebuilt on the next check.",
        "Menü her seferinde Homebrew'a sormak yerine bunu okur. Silmek güvenlidir, sonraki kontrolde yeniden oluşur."
    )
    static let filesHelp = Localized(
        "Settings, rules and history live here. Everything on these pages is written to those files, so the terminal and the app always agree.",
        "Ayarlar, kurallar ve geçmiş burada. Bu sayfalardaki her şey o dosyalara yazılır, böylece terminal ile uygulama hep aynı şeyi görür."
    )
}

extension UIStrings {
    static let application = Localized("Application", "Uygulama")
}

extension UIStrings {
    static let openGitHubReleases = Localized("Open GitHub releases", "GitHub sürümlerini aç")
}

extension UIStrings {
    static let mappingApplied = Localized(
        "Applied — this app is now shown as Homebrew-managed",
        "Uygulandı — bu uygulama artık Homebrew yönetiminde görünüyor"
    )
    static let mappingValid = Localized(
        "That cask is installed",
        "Bu cask kurulu"
    )
    static let mappingUnknownCask = Localized(
        "No installed cask with that name — the mapping will have no effect",
        "Bu isimde kurulu bir cask yok — eşleme etkisiz kalır"
    )
}

extension UIStrings {
    static let manuallyMappedHelp = Localized(
        "Manually mapped in Name Mapping — this is not the automatic guess",
        "İsim Eşlemesi'nde elle eşlendi — otomatik tahmin değil"
    )
    static let homebrewPageTitle = Localized(
        "Open the Homebrew page for this app?",
        "Bu uygulamanın Homebrew sayfası açılsın mı?"
    )
    static let githubReleasesTitle = Localized(
        "Open the GitHub releases page for this app?",
        "Bu uygulamanın GitHub sürümler sayfası açılsın mı?"
    )
    static let openInBrowser = Localized("Open in Browser", "Tarayıcıda Aç")
}

extension UIStrings {
    static let officialWebsiteTitle = Localized(
        "Open the official website for this app?",
        "Bu uygulamanın resmi sitesi açılsın mı?"
    )
    static let openOfficialWebsite = Localized("Open official website", "Resmi siteyi aç")
}

extension UIStrings {
    static let editLinks = Localized("Edit Links…", "Bağlantıları Düzenle…")
    static let editLinksTitleFormat = Localized("Edit Links for %@", "%@ için Bağlantıları Düzenle")
    static let editLinksHelp = Localized(
        "Local only — this stays on this Mac and only affects what you see here. Leave a field blank to keep the automatically detected value.",
        """
        Sadece yerel — bu ayar yalnızca bu Mac'te kalır ve sadece burada gördüğünüzü etkiler. Otomatik bulunan değeri korumak \
        için alanı boş bırakın.
        """
    )
    static let officialWebsiteField = Localized("Official website", "Resmi site")
    static let githubRepoField = Localized("GitHub repository", "GitHub deposu")
    static let invalidWebsiteURL = Localized("Must be a valid https:// address", "Geçerli bir https:// adresi olmalı")
    static let invalidGithubRepo = Localized("Must look like owner/repository", "owner/repository biçiminde olmalı")
    static let resetToAutomatic = Localized("Reset to Automatic", "Otomatiğe Sıfırla")
    static let save = Localized("Save", "Kaydet")
    static let customLinksHelp = Localized(
        "One or both links were corrected by hand — right-click to edit or reset",
        "Bir veya iki bağlantı elle düzeltildi — düzenlemek veya sıfırlamak için sağ tıklayın"
    )
}

extension UIStrings {
    static let moreOptions = Localized("More options", "Daha fazla seçenek")
    static let editTrackingMethod = Localized("Edit Tracking Method…", "Takip Yöntemini Düzenle…")
    static let editHomebrewMapping = Localized("Edit Homebrew Mapping…", "Homebrew Eşlemesini Düzenle…")
    static let editTrackingTitleFormat = Localized("Edit Tracking for %@", "%@ için Takibi Düzenle")
    static let editTrackingHelp = Localized(
        "Local only. Only needed when the automatic detection is wrong or missing — most apps never need a rule here.",
        "Sadece yerel. Yalnızca otomatik tespit yanlış veya eksikse gerekir — çoğu uygulamanın buna ihtiyacı olmaz."
    )
    static let invalidIdentifier = Localized("This does not look right for the selected method", "Seçilen yöntem için bu doğru görünmüyor")
    static let editMappingTitleFormat = Localized("Edit Homebrew Mapping for %@", "%@ için Homebrew Eşlemesini Düzenle")
    static let editMappingHelp = Localized(
        "Local only. Maps this app to a specific Homebrew cask when the name cannot be guessed automatically.",
        "Sadece yerel. İsimden otomatik tahmin edilemeyen durumlarda bu uygulamayı belirli bir Homebrew cask'ine eşler."
    )
}

extension UIStrings {
    static let openGitHubRepository = Localized("Open GitHub repository", "GitHub deposunu aç")
    static let githubRepositoryTitle = Localized(
        "Open the GitHub repository for this app?",
        "Bu uygulamanın GitHub deposu açılsın mı?"
    )
}

extension UIStrings {
    static let homebrewVersionLabel = Localized("Homebrew version", "Homebrew sürümü")
    static let homebrewDatabaseLabel = Localized("Database last updated", "Veritabanı son güncelleme")
    static let homebrewStaleHelp = Localized(
        "Homebrew has no versions to check for the way an app does — \"Check Homebrew\" pulls the latest metadata without upgrading anything.",
        "Homebrew'un bir uygulama gibi kontrol edilecek sürümü yok — \"Homebrew'u Denetle\" hiçbir şeyi güncellemeden en son verileri çeker."
    )
    static let checkHomebrewNow = Localized("Check Homebrew", "Homebrew'u Denetle")
    static let checkHomebrewNowHelp = Localized(
        "Pulls the latest Homebrew and tap metadata (\"brew update\") without upgrading any package.",
        "En son Homebrew ve tap verilerini çeker (\"brew update\"), hiçbir paketi güncellemez."
    )
}

extension UIStrings {
    static let runInTerminal = Localized("Run updates in Terminal", "Güncellemeleri Terminal'de çalıştır")
    static let runInTerminalHelp = Localized(
        """
        Off by default: updates run in the background and show progress right here in the app. Turn this on to watch (and \
        stop) them in a terminal window instead.
        """,
        """
        Varsayılan kapalı: güncellemeler arka planda çalışır, ilerleme burada, uygulama içinde gösterilir. Bunu açarsanız \
        güncellemeleri bir terminal penceresinde izleyebilir (ve durdurabilir)siniz.
        """
    )

    // MARK: - macOS Permissions

    static let sectionPermissions = Localized("macOS Permissions", "macOS İzinleri")
    static let sectionPermissionsHelp = Localized(
        "Grant these in System Settings for Terminal and MacUpdaterGuide if updates or app migrations fail with permission errors.",
        "Güncelleme veya Homebrew'e taşıma izin hatası verirse Sistem Ayarları'nda Terminal ve MacUpdaterGuide için bu izinleri açın."
    )
    static let openPrivacySettings = Localized("Privacy & Security…", "Gizlilik ve Güvenlik…")
    static let openPermissionPane = Localized("Open Settings", "İzni Aç")
    static let permStatusAllowed = Localized("Allowed", "Açık")
    static let permStatusOff = Localized("Off", "Kapalı")
    static let permStatusCheck = Localized("Managed in Settings", "Ayarlardan yönetilir")
    static let permFullDiskAccessHelp = Localized(
        "Only needed if system-protected app bundles or caches report access denials. Requires restarting the app after enabling.",
        "Yalnızca sistem korumalı uygulama paketleri veya önbellekler erişim hatası verirse gerekir. Açtıktan sonra uygulamayı yeniden başlatın."
    )

    static let permAppManagement = Localized("App Management", "Uygulama Yönetimi")
    static let permAppManagementHelp = Localized(
        "Allows updating or adopting apps inside /Applications (e.g. Google Chrome) without 'Operation not permitted'.",
        "/Applications içindeki uygulamaları (ör. Google Chrome) 'Operation not permitted' hatası olmadan güncelleyip taşıyabilmeyi sağlar."
    )
    static let permAutomation = Localized("Automation", "Otomasyon")
    static let permAutomationHelp = Localized(
        "Allows opening Terminal or iTerm2 windows directly when 'Run updates in Terminal' is enabled.",
        "'Güncellemeleri Terminal'de çalıştır' açıkken Terminal veya iTerm2 penceresini doğrudan açabilmeyi sağlar."
    )
    static let permNotifications = Localized("Notifications", "Bildirimler")
    static let permNotificationsHelp = Localized(
        "Shows native macOS alerts when updates are available or finish.",
        "Yeni güncelleme bulunduğunda veya işlem bittiğinde macOS bildirimi gösterir."
    )
    static let permFullDiskAccess = Localized("Full Disk Access (Optional)", "Tam Disk Erişimi (İsteğe Bağlı)")
}
