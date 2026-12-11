import Foundation

// MARK: - Move to Homebrew page

extension UIStrings {
    static let migrateIntro = Localized(
        "Applications you installed by hand that Homebrew could keep up to date instead.",
        "Elle kurduğunuz, bunun yerine Homebrew'in güncel tutabileceği uygulamalar."
    )
    static let migrateExplain = Localized(
        """
        Scanning only reads what is already on your Mac - the cask descriptions Homebrew ships and each app's own \
        version information. Nothing is downloaded, installed or moved until you pick something.
        """,
        """
        Tarama yalnızca Mac'inizde hâlihazırda bulunanları okur: Homebrew'in getirdiği cask tanımlarını ve her \
        uygulamanın kendi sürüm bilgisini. Siz bir şey seçene kadar hiçbir şey indirilmez, kurulmaz veya taşınmaz.
        """
    )
    static let migrateScanButton = Localized("Start Scan", "Taramayı Başlat")
    static let migrateRescanButton = Localized("Scan Again", "Yeniden Tara")
    static let migrateScanning = Localized("Scanning…", "Taranıyor…")
    static let migrateScanCost = Localized(
        "The scan asks Homebrew about every unmanaged app, so it takes a moment and is never run on its own.",
        "Tarama, yönetilmeyen her uygulama için Homebrew'e soru sorar; bu yüzden biraz sürer ve kendiliğinden hiç çalışmaz."
    )

    static let migrateNeverScanned = Localized("No scan yet", "Henüz tarama yok")
    static let migrateNeverScannedDetail = Localized(
        "Run a scan to see which of your applications Homebrew could take over.",
        "Hangi uygulamalarınızı Homebrew'in devralabileceğini görmek için bir tarama çalıştırın."
    )
    static let migrateNothingFound = Localized("Nothing to move", "Taşınacak bir şey yok")
    static let migrateNothingFoundDetail = Localized(
        "Every application on this Mac is already managed by Homebrew, the App Store, or has no cask to move to.",
        "Bu Mac'teki tüm uygulamalar zaten Homebrew veya App Store tarafından yönetiliyor ya da taşınabilecekleri bir cask yok."
    )

    static let migrateSectionReady = Localized("Ready to move", "Taşınmaya hazır")
    static let migrateSectionReadyDetail = Localized(
        "Homebrew can take these over in place, without downloading them again.",
        "Homebrew bunları yeniden indirmeden, olduğu yerde devralabilir."
    )
    static let migrateSectionConfirm = Localized("Needs your confirmation", "Onayınız gerekiyor")
    static let migrateSectionConfirmDetail = Localized(
        "The installed copy is not the version the cask ships, so moving it replaces the app.",
        "Kurulu kopya cask'in getirdiği sürüm değil; taşımak uygulamanın yerine yenisini koyar."
    )
    static let migrateSectionBlocked = Localized("Cannot be moved", "Taşınamaz")
    static let migrateSectionBlockedDetail = Localized(
        "Listed so you know why, rather than left out.",
        "Dışarıda bırakılmak yerine, nedenini bilesiniz diye listelendi."
    )

    static let migrateSelected = Localized("Move Selected", "Seçilenleri Taşı")
    static let migrateOne = Localized("Move", "Taşı")
    static let migrateSelectAll = Localized("Select All", "Tümünü Seç")
    static let migrateSelectNone = Localized("Select None", "Seçimi Kaldır")
    static let migrateSelectedCountFormat = Localized("%d selected", "%d seçili")
    static let migrateDone = Localized("Moved", "Taşındı")
    static let migrateFailed = Localized("Not moved", "Taşınamadı")

    static let migrateUnverified = Localized("Unverified", "Doğrulanmamış")
    static let migrateUnverifiedDetail = Localized(
        "Check the cask page before moving this one.",
        "Bunu taşımadan önce cask sayfasını kontrol edin."
    )
    static let migrateViewCask = Localized("View cask", "Cask'i görüntüle")
    static let migrateInstalledVersion = Localized("Installed", "Kurulu")
    static let migrateCaskVersion = Localized("Cask", "Cask")

    // The version-mismatch confirmation sheet.
    static let migrateConfirmTitleFormat = Localized(
        "Replace %@ with the Homebrew version?",
        "%@ Homebrew sürümüyle değiştirilsin mi?"
    )
    static let migrateConfirmBody = Localized(
        """
        Homebrew will not take over a copy that differs from the version it ships, so this downloads the cask's \
        version and puts it in place of the application you have. Your copy is moved aside first and put back if the \
        install fails.
        """,
        """
        Homebrew, getirdiği sürümden farklı bir kopyayı devralmaz; bu yüzden cask'in sürümü indirilip elinizdeki \
        uygulamanın yerine konur. Kopyanız önce bir kenara alınır ve kurulum başarısız olursa geri konur.
        """
    )
    static let migrateConfirmDowngrade = Localized(
        "The version you have is newer than the one Homebrew ships. Moving it now would take you back to the older version.",
        "Elinizdeki sürüm Homebrew'in getirdiğinden daha yeni. Şimdi taşımak sizi eski sürüme geri götürür."
    )
    static let migrateConfirmAction = Localized("Replace and Move", "Değiştir ve Taşı")

    static let migrateEngineTooOld = Localized(
        "Update the toolkit first",
        "Önce araç setini güncelleyin"
    )
    static let migrateEngineTooOldDetail = Localized(
        """
        The installed engine cannot look for apps to move. Re-run setup_mac.sh to install a version that can.
        """,
        """
        Kurulu motor taşınacak uygulamaları arayamıyor. Bunu yapabilen bir sürüm kurmak için setup_mac.sh'yi yeniden çalıştırın.
        """
    )
    /// Shown under a needs-root row: the engine will not escalate, so the one
    /// route left is the user's own terminal, and the command has to be there
    /// to copy.
    static let migrateRunYourselfFormat = Localized(
        "Run this yourself in Terminal: brew install --cask %@",
        "Bunu Terminal'de kendiniz çalıştırın: brew install --cask %@"
    )
}

// MARK: - Uninstall page

extension UIStrings {
    static let tabUninstall = Localized("Uninstall", "Kaldır")
    static let uninstallIntro = Localized(
        "Remove the toolkit, or just the parts of it you no longer want.",
        "Aracı tamamen ya da yalnızca artık istemediğiniz parçalarını kaldırın."
    )
    static let uninstallExplain = Localized(
        """
        Tick what should go and press Remove. This runs the same uninstall.sh the terminal walkthrough runs, with \
        your choices already made - so nothing asks you anything and nothing you left unticked is touched.
        """,
        """
        Gitmesini istediklerinizi işaretleyip Kaldır'a basın. Bu, terminaldeki adım adım kaldırmanın çalıştırdığı \
        uninstall.sh'nin aynısını, seçimleriniz önceden yapılmış hâlde çalıştırır: size hiçbir şey sorulmaz ve \
        işaretlemediğiniz hiçbir şeye dokunulmaz.
        """
    )
    static let uninstallNothingToRemove = Localized("nothing to remove", "kaldırılacak bir şey yok")
    static let uninstallSelectAll = Localized("Select All", "Tümünü Seç")
    static let uninstallSelectNone = Localized("Select None", "Hiçbirini Seçme")
    static let uninstallDryRun = Localized("Dry run (change nothing)", "Kuru çalıştırma (hiçbir şeyi değiştirme)")
    static let uninstallDryRunHelp = Localized(
        "Report what each ticked item would remove, without removing it.",
        "İşaretli her ögenin neyi kaldıracağını, kaldırmadan bildirir."
    )
    static let uninstallLoginItemToggle = Localized("Turn off Open at Login", "Girişte Açılmayı Kapat")
    static let uninstallLoginItemHelp = Localized(
        """
        The app registers itself through macOS, which only the app itself can undo - a script cannot. This does it \
        before anything else is removed.
        """,
        """
        Uygulama kendini macOS üzerinden kaydeder; bunu yalnızca uygulamanın kendisi geri alabilir, bir betik \
        alamaz. Bu seçenek, başka hiçbir şey kaldırılmadan önce onu geri alır.
        """
    )
    static let uninstallRemoveSelected = Localized("Remove Selected", "Seçilenleri Kaldır")
    static let uninstallRunning = Localized("Removing…", "Kaldırılıyor…")
    static let uninstallConfirmTitle = Localized("Remove the ticked items?", "İşaretli ögeler kaldırılsın mı?")
    static let uninstallConfirmBodyFormat = Localized(
        "%d item(s) will be removed. This cannot be undone.",
        "%d öge kaldırılacak. Bu işlem geri alınamaz."
    )
    static let uninstallConfirmAction = Localized("Remove", "Kaldır")
    static let uninstallResults = Localized("Result", "Sonuç")
    static let uninstallOutcomeRemoved = Localized("Removed", "Kaldırıldı")
    static let uninstallOutcomeSkipped = Localized("Nothing to do", "Yapılacak bir şey yok")
    static let uninstallOutcomeFailed = Localized("Failed", "Başarısız")
    static let uninstallOutcomeDryRun = Localized("Would be removed", "Kaldırılacaktı")
    static let uninstallQuitting = Localized(
        "The app has been removed and will close in a moment.",
        "Uygulama kaldırıldı ve birazdan kapanacak."
    )
    static let uninstallQuitNow = Localized("Quit Now", "Şimdi Kapat")
    static let uninstallHomebrewNote = Localized(
        """
        Homebrew itself is never removed here. It is a system-wide package manager holding software that has nothing \
        to do with this toolkit - see brew.sh if you want it gone.
        """,
        """
        Homebrew'un kendisi burada hiçbir zaman kaldırılmaz. Bu araçla ilgisi olmayan yazılımları da barındıran, \
        sistem geneli bir paket yöneticisidir; kaldırmak isterseniz brew.sh adresine bakın.
        """
    )

    // Shown when setup_mac.sh was never run, so there is no uninstall.sh to
    // drive - the app was installed straight from the disk image.
    static let uninstallNoScript = Localized("The engine is not installed", "Motor kurulu değil")
    static let uninstallNoScriptDetail = Localized(
        """
        This Mac has no uninstall.sh, which means setup_mac.sh never ran here and the toolkit's plugin, settings and \
        cache were never created. Only the app itself is on disk. Removing it below moves it to the Trash and clears \
        the preferences it stored.
        """,
        """
        Bu Mac'te uninstall.sh yok; yani setup_mac.sh burada hiç çalışmamış, aracın eklentisi, ayarları ve önbelleği \
        hiç oluşmamış. Diskte yalnızca uygulamanın kendisi var. Aşağıdan kaldırmak onu Çöp Kutusu'na taşır ve \
        sakladığı tercihleri temizler.
        """
    )
    static let uninstallRemoveApp = Localized("Remove This Application", "Bu Uygulamayı Kaldır")
    static let uninstallTrashFailedFormat = Localized(
        "Could not move the app to the Trash: %@",
        "Uygulama Çöp Kutusu'na taşınamadı: %@"
    )
}
