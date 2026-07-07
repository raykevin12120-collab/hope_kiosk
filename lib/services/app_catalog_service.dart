/// Defines known Android app templates, a default Safe Browser allowlist,
/// and helpers to scan installed packages.
class AppCatalogEntry {
  const AppCatalogEntry({
    required this.packageName,
    required this.displayName,
    required this.category,
    required this.playStoreUrl,
    this.iconLetter = 'A',
    this.essential = false,
  });

  final String packageName;
  final String displayName;
  final String category;
  final String playStoreUrl;
  final String iconLetter;
  final bool essential;

  String get marketUrl =>
      'https://play.google.com/store/apps/details?id=$packageName';
}

enum AppCatalogCategory {
  communication,
  productivity,
  education,
  media,
  utilities,
  healthWellness,
  navigation,
  faith,
  games,
  employment,
  reading,
  all,
}

extension AppCatalogCategoryLabel on AppCatalogCategory {
  String get label {
    switch (this) {
      case AppCatalogCategory.communication:
        return 'Communication';
      case AppCatalogCategory.productivity:
        return 'Productivity';
      case AppCatalogCategory.education:
        return 'Education';
      case AppCatalogCategory.media:
        return 'Media';
      case AppCatalogCategory.utilities:
        return 'Utilities';
      case AppCatalogCategory.healthWellness:
        return 'Health & Wellness';
      case AppCatalogCategory.navigation:
        return 'Navigation';
      case AppCatalogCategory.faith:
        return 'Faith';
      case AppCatalogCategory.games:
        return 'Games';
      case AppCatalogCategory.employment:
        return 'Employment';
      case AppCatalogCategory.reading:
        return 'Reading';
      case AppCatalogCategory.all:
        return 'All';
    }
  }
}

class AppCatalogResult {
  const AppCatalogResult({required this.entry, required this.isInstalled});

  final AppCatalogEntry entry;
  final bool isInstalled;
}

class AppCatalogService {
  AppCatalogService._();

  // ─── Master Catalog ──────────────────────────────────────────────────────

  static const List<AppCatalogEntry> _catalog = [
    // Communication
    AppCatalogEntry(
      packageName: 'com.android.dialer',
      displayName: 'Phone Dialer',
      category: 'Communication',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.dialer',
      iconLetter: 'D',
      essential: true,
    ),
    AppCatalogEntry(
      packageName: 'com.google.android.apps.messaging',
      displayName: 'Messages',
      category: 'Communication',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.apps.messaging',
      iconLetter: 'M',
      essential: true,
    ),
    AppCatalogEntry(
      packageName: 'com.google.android.gm',
      displayName: 'Gmail',
      category: 'Communication',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.gm',
      iconLetter: 'G',
    ),
    AppCatalogEntry(
      packageName: 'com.microsoft.office.outlook',
      displayName: 'Outlook',
      category: 'Communication',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.microsoft.office.outlook',
      iconLetter: 'O',
    ),

    // Productivity
    AppCatalogEntry(
      packageName: 'com.google.android.calendar',
      displayName: 'Calendar',
      category: 'Productivity',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.calendar',
      iconLetter: 'C',
    ),
    AppCatalogEntry(
      packageName: 'com.google.android.keep',
      displayName: 'Google Keep',
      category: 'Productivity',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.keep',
      iconLetter: 'K',
    ),
    // Calculator — multiple manufacturer variants
    AppCatalogEntry(
      packageName: 'com.android.calculator2',
      displayName: 'Calculator',
      category: 'Productivity',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.calculator',
      iconLetter: 'C',
      essential: true,
    ),
    AppCatalogEntry(
      packageName: 'com.mediatek.calculator',
      displayName: 'Calculator (MediaTek)',
      category: 'Productivity',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.calculator',
      iconLetter: 'C',
    ),
    AppCatalogEntry(
      packageName: 'com.sec.android.app.popupcalculator',
      displayName: 'Calculator (Samsung)',
      category: 'Productivity',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.calculator',
      iconLetter: 'C',
    ),
    // Clock — multiple manufacturer variants
    AppCatalogEntry(
      packageName: 'com.android.deskclock',
      displayName: 'Clock',
      category: 'Productivity',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.deskclock',
      iconLetter: 'C',
      essential: true,
    ),
    AppCatalogEntry(
      packageName: 'com.mediatek.deskclock',
      displayName: 'Clock (MediaTek)',
      category: 'Productivity',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.deskclock',
      iconLetter: 'C',
    ),
    AppCatalogEntry(
      packageName: 'com.sec.android.app.clockpackage',
      displayName: 'Clock (Samsung)',
      category: 'Productivity',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.deskclock',
      iconLetter: 'C',
    ),
    AppCatalogEntry(
      packageName: 'com.linkedin.android',
      displayName: 'LinkedIn',
      category: 'Productivity',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.linkedin.android',
      iconLetter: 'L',
    ),

    // Education
    AppCatalogEntry(
      packageName: 'org.khanacademy.android',
      displayName: 'Khan Academy',
      category: 'Education',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=org.khanacademy.android',
      iconLetter: 'K',
    ),
    AppCatalogEntry(
      packageName: 'com.duolingo',
      displayName: 'Duolingo',
      category: 'Education',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.duolingo',
      iconLetter: 'D',
    ),

    // Media
    AppCatalogEntry(
      packageName: 'com.google.android.youtube',
      displayName: 'YouTube',
      category: 'Media',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.youtube',
      iconLetter: 'Y',
    ),
    AppCatalogEntry(
      packageName: 'com.spotify.music',
      displayName: 'Spotify',
      category: 'Media',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.spotify.music',
      iconLetter: 'S',
    ),
    AppCatalogEntry(
      packageName: 'com.audible.application',
      displayName: 'Audible',
      category: 'Media',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.audible.application',
      iconLetter: 'A',
    ),

    // Utilities
    AppCatalogEntry(
      packageName: 'com.android.camera',
      displayName: 'Camera',
      category: 'Utilities',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.GoogleCamera',
      iconLetter: 'C',
    ),
    AppCatalogEntry(
      packageName: 'com.google.android.apps.photos',
      displayName: 'Google Photos',
      category: 'Utilities',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.apps.photos',
      iconLetter: 'P',
    ),
    AppCatalogEntry(
      packageName: 'com.google.android.apps.docs',
      displayName: 'Google Docs',
      category: 'Utilities',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.apps.docs',
      iconLetter: 'D',
    ),

    // Navigation
    AppCatalogEntry(
      packageName: 'com.google.android.apps.maps',
      displayName: 'Google Maps',
      category: 'Navigation',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.apps.maps',
      iconLetter: 'M',
    ),

    // Faith
    AppCatalogEntry(
      packageName: 'com.sirma.mobile.bible.android',
      displayName: 'YouVersion Bible',
      category: 'Faith',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.sirma.mobile.bible.android',
      iconLetter: 'B',
    ),

    // Reading
    AppCatalogEntry(
      packageName: 'com.amazon.kindle',
      displayName: 'Kindle',
      category: 'Reading',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.amazon.kindle',
      iconLetter: 'K',
    ),
    AppCatalogEntry(
      packageName: 'com.overdrive.mobile.android.libby',
      displayName: 'Libby (Library)',
      category: 'Reading',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.overdrive.mobile.android.libby',
      iconLetter: 'L',
    ),

    // Employment
    AppCatalogEntry(
      packageName: 'com.indeed.android.jobsearch',
      displayName: 'Indeed Job Search',
      category: 'Employment',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.indeed.android.jobsearch',
      iconLetter: 'I',
    ),
    AppCatalogEntry(
      packageName: 'com.glassdoor.app',
      displayName: 'Glassdoor',
      category: 'Employment',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.glassdoor.app',
      iconLetter: 'G',
    ),
    AppCatalogEntry(
      packageName: 'com.monster.android',
      displayName: 'Monster Jobs',
      category: 'Employment',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.monster.android',
      iconLetter: 'M',
    ),
    AppCatalogEntry(
      packageName: 'com.careerbuilder',
      displayName: 'CareerBuilder',
      category: 'Employment',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.careerbuilder',
      iconLetter: 'C',
    ),
    AppCatalogEntry(
      packageName: 'com.ziprecruiter',
      displayName: 'ZipRecruiter',
      category: 'Employment',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.ziprecruiter',
      iconLetter: 'Z',
    ),

    // Health & Wellness
    AppCatalogEntry(
      packageName: 'com.google.android.apps.fitness',
      displayName: 'Google Fit',
      category: 'Health & Wellness',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.apps.fitness',
      iconLetter: 'F',
    ),

    // Education (continued)
    AppCatalogEntry(
      packageName: 'org.edx.mobile',
      displayName: 'edX',
      category: 'Education',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=org.edx.mobile',
      iconLetter: 'E',
    ),
    AppCatalogEntry(
      packageName: 'com.udemy',
      displayName: 'Udemy',
      category: 'Education',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.udemy',
      iconLetter: 'U',
    ),
    AppCatalogEntry(
      packageName: 'com.desmos.calculator',
      displayName: 'Desmos Calculator',
      category: 'Education',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.desmos.calculator',
      iconLetter: 'D',
    ),
    AppCatalogEntry(
      packageName: 'gov.nasa',
      displayName: 'NASA',
      category: 'Education',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=gov.nasa',
      iconLetter: 'N',
    ),

    // Media (continued)
    AppCatalogEntry(
      packageName: 'com.google.android.apps.youtube.music',
      displayName: 'YouTube Music',
      category: 'Media',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.apps.youtube.music',
      iconLetter: 'Y',
    ),
    AppCatalogEntry(
      packageName: 'com.google.android.apps.magazines',
      displayName: 'Google News',
      category: 'Media',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.apps.magazines',
      iconLetter: 'N',
    ),

    // Faith (continued)
    AppCatalogEntry(
      packageName: 'com.logos.androidlogos',
      displayName: 'Logos Bible Study',
      category: 'Faith',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.logos.androidlogos',
      iconLetter: 'L',
    ),
    AppCatalogEntry(
      packageName: 'com.hallow.app',
      displayName: 'Hallow Prayer',
      category: 'Faith',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.hallow.app',
      iconLetter: 'H',
    ),
    AppCatalogEntry(
      packageName: 'com.blueletterbible',
      displayName: 'Blue Letter Bible',
      category: 'Faith',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.blueletterbible',
      iconLetter: 'B',
    ),

    // Games — Religious
    AppCatalogEntry(
      packageName: 'com.bible.trivia.quiz',
      displayName: 'Bible Trivia',
      category: 'Games',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.bible.trivia.quiz',
      iconLetter: 'B',
    ),
    AppCatalogEntry(
      packageName: 'com.bible.wordsearch',
      displayName: 'Bible Word Search',
      category: 'Games',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.bible.wordsearch',
      iconLetter: 'W',
    ),
    AppCatalogEntry(
      packageName: 'com.bible.crossword',
      displayName: 'Bible Crossword',
      category: 'Games',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.bible.crossword',
      iconLetter: 'C',
    ),

    // Games — Puzzle / Brain Teasers
    AppCatalogEntry(
      packageName: 'com.easybrain.sudoku',
      displayName: 'Sudoku',
      category: 'Games',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.easybrain.sudoku',
      iconLetter: 'S',
    ),
    AppCatalogEntry(
      packageName: 'com.chess',
      displayName: 'Chess',
      category: 'Games',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.chess',
      iconLetter: 'C',
    ),
    AppCatalogEntry(
      packageName: 'com.nytimes.crossword',
      displayName: 'NYT Crossword',
      category: 'Games',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.nytimes.crossword',
      iconLetter: 'N',
    ),
    AppCatalogEntry(
      packageName: 'com.easybrain.wordcross',
      displayName: 'Word Cross',
      category: 'Games',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.easybrain.wordcross',
      iconLetter: 'W',
    ),
    AppCatalogEntry(
      packageName: 'com.solitairestudio',
      displayName: 'Solitaire',
      category: 'Games',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.solitairestudio',
      iconLetter: 'S',
    ),
    AppCatalogEntry(
      packageName: 'com.easybrain.brain',
      displayName: 'Brain Training',
      category: 'Games',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.easybrain.brain',
      iconLetter: 'B',
    ),
    // Weather
    AppCatalogEntry(
      packageName: 'com.google.android.apps.weather',
      displayName: 'Google Weather',
      category: 'Utilities',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.apps.weather',
      iconLetter: 'W',
    ),
    // File Explorer
    AppCatalogEntry(
      packageName: 'com.google.android.apps.nbu.files',
      displayName: 'Files by Google',
      category: 'Utilities',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=com.google.android.apps.nbu.files',
      iconLetter: 'F',
    ),
    AppCatalogEntry(
      packageName: 'me.zhanghai.android.files',
      displayName: 'Material Files',
      category: 'Utilities',
      playStoreUrl:
          'https://play.google.com/store/apps/details?id=me.zhanghai.android.files',
      iconLetter: 'F',
    ),
  ];

  static List<AppCatalogEntry> get defaultCatalog =>
      List.unmodifiable(_catalog);

  static List<AppCatalogEntry> get essentialApps =>
      _catalog.where((e) => e.essential).toList(growable: false);

  static List<AppCatalogCategory> get categories => AppCatalogCategory.values
      .where((c) => c != AppCatalogCategory.all)
      .toList(growable: false);

  static List<AppCatalogEntry> forCategory(AppCatalogCategory cat) {
    if (cat == AppCatalogCategory.all) return defaultCatalog;
    return _catalog
        .where((e) => e.category == cat.label)
        .toList(growable: false);
  }

  // ─── Default Safe Browser Allowlist ──────────────────────────────────────

  static const List<String> defaultSafeBrowserAllowlist = [
    'google.com',
    'wikipedia.org',
    'weather.gov',
    'youtube.com',
    'khanacademy.org',
    'duolingo.com',
    'linkedin.com',
    'indeed.com',
    'openbible.info',
    'biblegateway.com',
    'spotify.com',
    'maps.google.com',
    'gmail.com',
    'calendar.google.com',
    'docs.google.com',
    'keep.google.com',
    'photos.google.com',
    'play.google.com',
    'outlook.live.com',
    'amazon.com',
    'libbyapp.com',
    'audible.com',
    'fitness.google.com',
  ];

  // ─── Package scanning ────────────────────────────────────────────────────

  /// Call the native bridge to check which packages are installed.
  /// Returns a set of installed package names.
  static Future<Set<String>> scanInstalledPackages({
    required List<String> packageNames,
  }) async {
    // Delegate to the Android bridge service — imported in the call site
    // to avoid a direct compile-time dependency.
    throw UnimplementedError(
      'Call scanCatalog() instead — it handles the bridge lookup internally.',
    );
  }

  // Intent action map — for native Android apps, we query what handles the intent
  static const Map<String, List<String>> _intentActions = {
    'com.android.dialer': ['intent:android.intent.action.DIAL'],
    'com.google.android.apps.messaging': [
      'intent:android.intent.action.SENDTO|sms',
    ],
    'com.android.camera': ['android.media.action.IMAGE_CAPTURE'],
    'com.google.android.apps.maps': ['geo://placeholder'],
    'com.google.android.gm': ['intent:android.intent.action.SENDTO|mailto'],
    'com.google.android.apps.photos': ['android.intent.action.VIEW|image'],
    'com.android.calculator2': ['intent:android.intent.action.MAIN|calculator'],
  };

  /// Scan the full catalog and return results with install status.
  /// [scanFunc] must be a function that takes a list of package names and
  /// returns the set of installed packages (typically from
  /// AndroidKioskBridgeService.scanInstalledPackages).
  /// [scanByIntentFunc] optionally queries which app handles each intent.
  static Future<List<AppCatalogResult>> scanCatalog({
    required Future<Set<String>> Function(List<String> packageNames) scanFunc,
    Future<Map<String, String>> Function(List<String> actions)?
    scanByIntentFunc,
  }) async {
    final packageNames = _catalog
        .map((e) => e.packageName)
        .toList(growable: false);
    final installed = await scanFunc(packageNames);

    // Also check native apps by intent if the bridge is available
    if (scanByIntentFunc != null) {
      try {
        // Collect all unique intent actions
        final allActions = _intentActions.values
            .expand((list) => list)
            .toSet()
            .toList(growable: false);
        if (allActions.isNotEmpty) {
          final intentResults = await scanByIntentFunc(allActions);
          // Map intent results back to catalog package names
          for (final entry in _intentActions.entries) {
            for (final action in entry.value) {
              final resolvedPkg = intentResults[action];
              if (resolvedPkg != null && resolvedPkg.isNotEmpty) {
                // This native app is installed — add BOTH the original
                // catalog pkg and the resolved pkg to the installed set
                installed.add(entry.key);
                installed.add(resolvedPkg);
              }
            }
          }
        }
      } catch (_) {
        // Intent scanning is best-effort — fall through to package name matching
      }
    }

    return _catalog
        .map(
          (entry) => AppCatalogResult(
            entry: entry,
            isInstalled: installed.contains(entry.packageName),
          ),
        )
        .toList(growable: false);
  }

  /// Build a list of package names for all selected entries.
  static List<String> selectedPackageNames(Set<String> selectedPackageNames) {
    return selectedPackageNames.toList(growable: false);
  }
}
