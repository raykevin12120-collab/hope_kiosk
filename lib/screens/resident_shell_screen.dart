import 'package:flutter/material.dart';

import '../services/android_kiosk_bridge_service.dart';
import '../services/kiosk_shell_action_parser.dart';
import '../services/kiosk_shell_service.dart';
import '../services/pin_service.dart';
import '../widgets/app_grid_tile.dart';
import 'deployment_manager_screen.dart';
import 'games_screen.dart';
import 'kiosk_setup_wizard_screen.dart';
import 'lock_screen.dart';
import 'safe_browser_screen.dart';

class ResidentShellScreen extends StatefulWidget {
  const ResidentShellScreen({super.key, this.initialUserId});

  final String? initialUserId;

  @override
  State<ResidentShellScreen> createState() => _ResidentShellScreenState();
}

class _ResidentShellScreenState extends State<ResidentShellScreen> {
  static const String _defaultUserId = 'kiosk_device';

  String? _userId;
  KioskShellSnapshot? _snapshot;
  bool _loading = true;
  int _titleTapCount = 0;
  DateTime? _lastTitleTap;

  // Quick Settings state
  int _batteryLevel = 0;
  bool _wifiEnabled = false;
  bool _btEnabled = false;
  int _ringerMode = 0;
  int _signalStrength = 0;
  bool _mobileDataEnabled = false;

  @override
  void initState() {
    super.initState();
    _userId = widget.initialUserId ?? _defaultUserId;
    _loadProfile();
    _loadQuickSettings();
  }

  Future<void> _loadProfile() async {
    try {
      final snapshot = await KioskShellService.loadSnapshot(_userId!);
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _loadQuickSettings() async {
    try {
      final battery = await AndroidKioskBridgeService.getBatteryLevel();
      final wifi = await AndroidKioskBridgeService.getWifiEnabled();
      final bt = await AndroidKioskBridgeService.getBluetoothEnabled();
      final ringer = await AndroidKioskBridgeService.getRingerMode();
      final sig = await AndroidKioskBridgeService.getSignalStrength();
      final md = await AndroidKioskBridgeService.getMobileDataEnabled();
      if (!mounted) return;
      setState(() {
        _batteryLevel = battery;
        _wifiEnabled = wifi;
        _btEnabled = bt;
        _ringerMode = ringer;
        _signalStrength = sig;
        _mobileDataEnabled = md;
      });
    } catch (_) {}
  }

  void _handleTitleTap() {
    final now = DateTime.now();
    if (_lastTitleTap != null &&
        now.difference(_lastTitleTap!) < const Duration(seconds: 1)) {
      _titleTapCount++;
    } else {
      _titleTapCount = 1;
    }
    _lastTitleTap = now;

    if (_titleTapCount >= 5) {
      _titleTapCount = 0;
      _promptAdminPin();
    }
  }

  void _handleLongPress() {
    _promptAdminPin();
  }

  Future<void> _promptAdminPin() async {
    final pin = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Admin Access'),
          content: TextField(
            controller: controller,
            obscureText: true,
            maxLength: 6,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Enter 6-digit PIN',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
              child: const Text('Enter'),
            ),
          ],
        );
      },
    );

    if (pin == null || pin.isEmpty) return;
    final ok = await PinService.verifyPin(pin);
    if (!mounted) return;

    if (ok) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => KioskSetupWizardScreen(initialUserId: _userId),
        ),
      );
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Incorrect PIN')));
    }
  }

  Future<void> _launchApp(String packageName) async {
    final result = await AndroidKioskBridgeService.launchCompanionApp(
      packageName: packageName,
    );
    if (!result && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('App not installed: $packageName'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _openSafeBrowser() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SafeBrowserScreen(
          homeUrl: _snapshot?.safeBrowserHomeUrl,
          urlAllowlist: _snapshot?.safeBrowserAllowlist ?? const [],
        ),
      ),
    );
  }

  void _openGames() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const GamesScreen()));
  }

  void _openLockScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const LockScreen(),
      ),
    );
  }

  void _openQuickSettings() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _QuickSettingsSheet(
        batteryLevel: _batteryLevel,
        wifiEnabled: _wifiEnabled,
        btEnabled: _btEnabled,
        ringerMode: _ringerMode,
        mobileDataEnabled: _mobileDataEnabled,
        onToggleMobileData: (val) async {
          setState(() => _mobileDataEnabled = val);
          await AndroidKioskBridgeService.setMobileDataEnabled(val);
        },
        onRefresh: () {
          _loadQuickSettings();
        },
      ),
    );
  }

  void _showSupport() {
    final contacts = _snapshot?.supportContacts ?? [];
    if (contacts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No support contacts configured.')),
      );
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Support Contacts'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: contacts.map((c) => Text(c)).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _handleQuickAction(KioskShellActionDescriptor action) {
    switch (action.type) {
      case 'app':
        _launchApp(action.target);
        break;
      case 'url':
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SafeBrowserScreen(
              homeUrl: action.target,
              urlAllowlist: _snapshot?.safeBrowserAllowlist ?? const [],
            ),
          ),
        );
        break;
      case 'cue':
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final quickActions = (_snapshot?.quickActions ?? [])
        .map((raw) => KioskShellActionDescriptor.parse(raw))
        .where((a) => a.isActionable)
        .toList();

    final ringerIcon = _ringerMode == 0
        ? Icons.volume_off
        : _ringerMode == 1
        ? Icons.vibration
        : Icons.volume_up;

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: _handleTitleTap,
          onLongPress: _handleLongPress,
          child: Text(_snapshot?.shellLabel ?? 'Hope Kiosk'),
        ),
        centerTitle: true,
        automaticallyImplyLeading: false,
        actions: [
          // Status chips
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: ActionChip(
              avatar: Icon(Icons.signal_cellular_alt, size: 16),
              label: Text(
                '$_signalStrength',
                style: const TextStyle(fontSize: 11),
              ),
              onPressed: _loadQuickSettings,
              visualDensity: VisualDensity.compact,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: ActionChip(
              avatar: Icon(Icons.battery_full, size: 16),
              label: Text(
                '$_batteryLevel%',
                style: const TextStyle(fontSize: 11),
              ),
              onPressed: _loadQuickSettings,
              visualDensity: VisualDensity.compact,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: ActionChip(
              avatar: Icon(
                _wifiEnabled ? Icons.wifi : Icons.wifi_off,
                size: 16,
              ),
              label: Text(
                _wifiEnabled ? 'WiFi' : 'Off',
                style: const TextStyle(fontSize: 11),
              ),
              onPressed: _loadQuickSettings,
              visualDensity: VisualDensity.compact,
            ),
          ),
          IconButton(
            icon: Icon(ringerIcon, size: 22),
            onPressed: _openQuickSettings,
            tooltip: 'Quick Settings',
          ),
          IconButton(
            icon: const Icon(Icons.support, size: 22),
            onPressed: _showSupport,
            tooltip: 'Support',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Expanded(
              child: GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  AppGridTile(
                    label: 'Lock',
                    icon: Icons.lock,
                    backgroundColor: Colors.red.shade100,
                    iconColor: Colors.red.shade700,
                    onTap: _openLockScreen,
                  ),
                  AppGridTile(
                    label: 'Settings',
                    icon: Icons.settings,
                    backgroundColor: Colors.grey.shade300,
                    iconColor: Colors.grey.shade700,
                    onTap: _openQuickSettings,
                  ),
                  AppGridTile(
                    label: 'Safe Browser',
                    icon: Icons.public,
                    backgroundColor: Colors.blue.shade100,
                    iconColor: Colors.blue.shade700,
                    onTap: _openSafeBrowser,
                  ),
                  AppGridTile(
                    label: 'Games',
                    icon: Icons.games,
                    backgroundColor: Colors.orange.shade100,
                    iconColor: Colors.orange.shade700,
                    onTap: _openGames,
                  ),
                  if (_snapshot?.companionApps.contains(
                        'com.king.candycrushsaga',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Candy Crush',
                      icon: Icons.cake,
                      backgroundColor: Colors.pink.shade100,
                      iconColor: Colors.pink.shade700,
                      onTap: () => _launchApp('com.king.candycrushsaga'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.t2ksports.nba2k',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'NBA 2K',
                      icon: Icons.sports_basketball,
                      backgroundColor: Colors.orange.shade200,
                      iconColor: Colors.orange.shade900,
                      onTap: () => _launchApp('com.t2ksports.nba2k'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.armorgames.cursedtreasure2',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Cursed Treasure 2',
                      icon: Icons.diamond,
                      backgroundColor: Colors.amber.shade200,
                      iconColor: Colors.amber.shade900,
                      onTap: () => _launchApp('com.armorgames.cursedtreasure2'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.ea.gp.maddennfl25',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Madden Mobile',
                      icon: Icons.sports_football,
                      backgroundColor: Colors.green.shade200,
                      iconColor: Colors.green.shade900,
                      onTap: () => _launchApp('com.ea.gp.maddennfl25'),
                    ),
                  if (_snapshot?.companionApps.contains('com.android.dialer') ??
                      true)
                    AppGridTile(
                      label: 'Phone',
                      icon: Icons.phone,
                      backgroundColor: Colors.green.shade100,
                      iconColor: Colors.green.shade700,
                      onTap: () => _launchApp('com.android.dialer'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.google.android.apps.messaging',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Messages',
                      icon: Icons.message,
                      backgroundColor: Colors.teal.shade100,
                      iconColor: Colors.teal.shade700,
                      onTap: () =>
                          _launchApp('com.google.android.apps.messaging'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.google.android.gm',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Gmail',
                      icon: Icons.email,
                      backgroundColor: Colors.red.shade100,
                      iconColor: Colors.red.shade700,
                      onTap: () => _launchApp('com.google.android.gm'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.sirma.mobile.bible.android',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Bible',
                      icon: Icons.menu_book,
                      backgroundColor: Colors.indigo.shade100,
                      iconColor: Colors.indigo.shade700,
                      onTap: () => _launchApp('com.sirma.mobile.bible.android'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.google.android.apps.maps',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Maps',
                      icon: Icons.map,
                      backgroundColor: Colors.amber.shade100,
                      iconColor: Colors.amber.shade700,
                      onTap: () => _launchApp('com.google.android.apps.maps'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.google.android.calendar',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Calendar',
                      icon: Icons.calendar_today,
                      backgroundColor: Colors.purple.shade100,
                      iconColor: Colors.purple.shade700,
                      onTap: () => _launchApp('com.google.android.calendar'),
                    ),
                  if (_snapshot?.companionApps.contains('com.android.camera') ??
                      true)
                    AppGridTile(
                      label: 'Camera',
                      icon: Icons.camera_alt,
                      backgroundColor: Colors.pink.shade100,
                      iconColor: Colors.pink.shade700,
                      onTap: () => _launchApp('com.android.camera'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.google.android.youtube',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'YouTube',
                      icon: Icons.play_circle,
                      backgroundColor: Colors.red.shade200,
                      iconColor: Colors.red.shade800,
                      onTap: () => _launchApp('com.google.android.youtube'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.indeed.android.jobsearch',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Find Jobs',
                      icon: Icons.work,
                      backgroundColor: Colors.blueGrey.shade100,
                      iconColor: Colors.blueGrey.shade700,
                      onTap: () => _launchApp('com.indeed.android.jobsearch'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'org.khanacademy.android',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Learn',
                      icon: Icons.school,
                      backgroundColor: Colors.lightGreen.shade100,
                      iconColor: Colors.lightGreen.shade700,
                      onTap: () => _launchApp('org.khanacademy.android'),
                    ),
                  if (_snapshot?.companionApps.contains('com.amazon.kindle') ??
                      true)
                    AppGridTile(
                      label: 'Kindle',
                      icon: Icons.menu_book,
                      backgroundColor: Colors.brown.shade100,
                      iconColor: Colors.brown.shade700,
                      onTap: () => _launchApp('com.amazon.kindle'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.overdrive.mobile.android.libby',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Library',
                      icon: Icons.local_library,
                      backgroundColor: Colors.cyan.shade100,
                      iconColor: Colors.cyan.shade700,
                      onTap: () =>
                          _launchApp('com.overdrive.mobile.android.libby'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.audible.application',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Audiobooks',
                      icon: Icons.headphones,
                      backgroundColor: Colors.deepPurple.shade100,
                      iconColor: Colors.deepPurple.shade700,
                      onTap: () => _launchApp('com.audible.application'),
                    ),
                  if (_snapshot?.companionApps.contains('com.duolingo') ?? true)
                    AppGridTile(
                      label: 'Duolingo',
                      icon: Icons.translate,
                      backgroundColor: Colors.lime.shade100,
                      iconColor: Colors.lime.shade700,
                      onTap: () => _launchApp('com.duolingo'),
                    ),
                  if (_snapshot?.companionApps.contains('com.spotify.music') ??
                      true)
                    AppGridTile(
                      label: 'Music',
                      icon: Icons.music_note,
                      backgroundColor: Colors.greenAccent.shade100,
                      iconColor: Colors.green.shade800,
                      onTap: () => _launchApp('com.spotify.music'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.pandora.android',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Pandora',
                      icon: Icons.radio,
                      backgroundColor: Colors.blue.shade100,
                      iconColor: Colors.blue.shade800,
                      onTap: () => _launchApp('com.pandora.android'),
                    ),
                  if (_snapshot?.companionApps.contains('com.aspiro.tidal') ??
                      true)
                    AppGridTile(
                      label: 'Tidal',
                      icon: Icons.headphones,
                      backgroundColor: Colors.black87,
                      iconColor: Colors.white,
                      onTap: () => _launchApp('com.aspiro.tidal'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.netflix.mediaclient',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Netflix',
                      icon: Icons.tv,
                      backgroundColor: Colors.red.shade800,
                      iconColor: Colors.white,
                      onTap: () => _launchApp('com.netflix.mediaclient'),
                    ),
                  if (_snapshot?.companionApps.contains('com.hulu.plus') ??
                      true)
                    AppGridTile(
                      label: 'Hulu',
                      icon: Icons.live_tv,
                      backgroundColor: Colors.green.shade700,
                      iconColor: Colors.white,
                      onTap: () => _launchApp('com.hulu.plus'),
                    ),
                  if (_snapshot?.companionApps.contains('com.squareup.cash') ??
                      true)
                    AppGridTile(
                      label: 'Cash App',
                      icon: Icons.attach_money,
                      backgroundColor: Colors.green.shade100,
                      iconColor: Colors.green.shade800,
                      onTap: () => _launchApp('com.squareup.cash'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.google.android.apps.tachyon',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Meet',
                      icon: Icons.video_call,
                      backgroundColor: Colors.teal.shade100,
                      iconColor: Colors.teal.shade700,
                      onTap: () =>
                          _launchApp('com.google.android.apps.tachyon'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.google.zxing.client.android',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'QR Scanner',
                      icon: Icons.qr_code_scanner,
                      backgroundColor: Colors.grey.shade200,
                      iconColor: Colors.grey.shade800,
                      onTap: () =>
                          _launchApp('com.google.zxing.client.android'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.android.calculator2',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Calculator',
                      icon: Icons.calculate,
                      backgroundColor: Colors.grey.shade200,
                      iconColor: Colors.grey.shade700,
                      onTap: () => _launchApp('com.android.calculator2'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.android.deskclock',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Clock',
                      icon: Icons.access_time,
                      backgroundColor: Colors.grey.shade200,
                      iconColor: Colors.grey.shade700,
                      onTap: () => _launchApp('com.android.deskclock'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.google.android.apps.weather',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Weather',
                      icon: Icons.cloud,
                      backgroundColor: Colors.lightBlue.shade100,
                      iconColor: Colors.lightBlue.shade700,
                      onTap: () =>
                          _launchApp('com.google.android.apps.weather'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.google.android.apps.nbu.files',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Files',
                      icon: Icons.folder,
                      backgroundColor: Colors.yellow.shade100,
                      iconColor: Colors.yellow.shade800,
                      onTap: () =>
                          _launchApp('com.google.android.apps.nbu.files'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'me.zhanghai.android.files',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'Files',
                      icon: Icons.folder_open,
                      backgroundColor: Colors.yellow.shade100,
                      iconColor: Colors.yellow.shade800,
                      onTap: () => _launchApp('me.zhanghai.android.files'),
                    ),
                  if (_snapshot?.companionApps.contains(
                        'com.linkedin.android',
                      ) ??
                      true)
                    AppGridTile(
                      label: 'LinkedIn',
                      icon: Icons.work_outline,
                      backgroundColor: Colors.blue.shade100,
                      iconColor: Colors.blue.shade700,
                      onTap: () => _launchApp('com.linkedin.android'),
                    ),
                  ...quickActions.map(
                    (action) => AppGridTile(
                      label: action.label,
                      icon: action.type == 'app'
                          ? Icons.apps
                          : action.type == 'url'
                          ? Icons.public
                          : Icons.touch_app,
                      onTap: () => _handleQuickAction(action),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Quick Settings Bottom Sheet ──────────────────────────────────────────

class _QuickSettingsSheet extends StatefulWidget {
  const _QuickSettingsSheet({
    required this.batteryLevel,
    required this.wifiEnabled,
    required this.btEnabled,
    required this.ringerMode,
    required this.mobileDataEnabled,
    required this.onToggleMobileData,
    required this.onRefresh,
  });

  final int batteryLevel;
  final bool wifiEnabled;
  final bool btEnabled;
  final int ringerMode;
  final bool mobileDataEnabled;
  final ValueChanged<bool> onToggleMobileData;
  final VoidCallback onRefresh;

  @override
  State<_QuickSettingsSheet> createState() => _QuickSettingsSheetState();
}

class _QuickSettingsSheetState extends State<_QuickSettingsSheet> {
  bool _wifi = false;
  bool _bt = false;
  int _ringer = 0;
  double _brightness = 0.5;
  int _volume = 5;
  int _screenTimeout = 120;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _wifi = widget.wifiEnabled;
    _bt = widget.btEnabled;
    _ringer = widget.ringerMode;
    _load();
  }

  Future<void> _load() async {
    try {
      final brightness = await AndroidKioskBridgeService.getBrightness();
      final volume = await AndroidKioskBridgeService.getVolume(3);
      if (!mounted) return;
      setState(() {
        _brightness = brightness / 255.0;
        _volume = volume;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _toggleWifi(bool val) async {
    setState(() => _wifi = val);
    await AndroidKioskBridgeService.setWifiEnabled(val);
  }

  Future<void> _toggleBt(bool val) async {
    setState(() => _bt = val);
    await AndroidKioskBridgeService.setBluetoothEnabled(val);
  }

  Future<void> _setRinger(int mode) async {
    setState(() => _ringer = mode);
    await AndroidKioskBridgeService.setRingerMode(mode);
  }

  Future<void> _setBrightness(double val) async {
    setState(() => _brightness = val);
    await AndroidKioskBridgeService.setBrightness((val * 255).round());
  }

  Future<void> _setVolume(double val) async {
    setState(() => _volume = val.round());
    await AndroidKioskBridgeService.setVolume(3, val.round());
  }

  Future<void> _setScreenTimeout(int mins) async {
    setState(() => _screenTimeout = mins);
    await AndroidKioskBridgeService.setScreenTimeout(mins * 60 * 1000);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) {
      return const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade400,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Quick Settings',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          // Battery
          Row(
            children: [
              const Icon(Icons.battery_full),
              const SizedBox(width: 8),
              Text('Battery: ${widget.batteryLevel}%'),
              const Spacer(),
              Icon(
                widget.batteryLevel > 50
                    ? Icons.battery_full
                    : widget.batteryLevel > 20
                    ? Icons.battery_alert
                    : Icons.battery_alert,
                color: widget.batteryLevel > 50
                    ? Colors.green
                    : widget.batteryLevel > 20
                    ? Colors.orange
                    : Colors.red,
              ),
            ],
          ),
          const Divider(),

          // WiFi toggle + settings button
          Row(
            children: [
              Expanded(
                child: SwitchListTile(
                  title: const Text('WiFi'),
                  value: _wifi,
                  onChanged: _toggleWifi,
                  secondary: Icon(_wifi ? Icons.wifi : Icons.wifi_off),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              TextButton.icon(
                onPressed: () => AndroidKioskBridgeService.openWifiSettings(),
                icon: const Icon(Icons.settings, size: 16),
                label: const Text('Networks', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),

          // Mobile Data toggle
          SwitchListTile(
            title: const Text('Mobile Data'),
            value: widget.mobileDataEnabled,
            onChanged: widget.onToggleMobileData,
            secondary: Icon(
              widget.mobileDataEnabled
                  ? Icons.signal_cellular_4_bar
                  : Icons.signal_cellular_off,
            ),
            dense: true,
          ),

          // Bluetooth toggle + devices button
          Row(
            children: [
              Expanded(
                child: SwitchListTile(
                  title: const Text('Bluetooth'),
                  value: _bt,
                  onChanged: _toggleBt,
                  secondary: Icon(
                    _bt ? Icons.bluetooth : Icons.bluetooth_disabled,
                  ),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              TextButton.icon(
                onPressed: () =>
                    AndroidKioskBridgeService.openBluetoothSettings(),
                icon: const Icon(Icons.settings, size: 16),
                label: const Text('Devices', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),

          // Ringer mode
          Row(
            children: [
              const SizedBox(width: 8),
              const Text('Sound:'),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Ring'),
                selected: _ringer == 2,
                onSelected: (_) => _setRinger(2),
              ),
              const SizedBox(width: 4),
              ChoiceChip(
                label: const Text('Vibrate'),
                selected: _ringer == 1,
                onSelected: (_) => _setRinger(1),
              ),
              const SizedBox(width: 4),
              ChoiceChip(
                label: const Text('Silent'),
                selected: _ringer == 0,
                onSelected: (_) => _setRinger(0),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Brightness
          Row(
            children: [
              const Icon(Icons.brightness_medium, size: 20),
              Expanded(
                child: Slider(
                  value: _brightness,
                  onChanged: (v) => setState(() => _brightness = v),
                  onChangeEnd: _setBrightness,
                ),
              ),
              const Icon(Icons.brightness_high, size: 20),
            ],
          ),

          // Volume
          Row(
            children: [
              const Icon(Icons.volume_down, size: 20),
              Expanded(
                child: Slider(
                  value: _volume.toDouble(),
                  min: 0,
                  max: 15,
                  divisions: 15,
                  onChanged: (v) => setState(() => _volume = v.round()),
                  onChangeEnd: _setVolume,
                ),
              ),
              const Icon(Icons.volume_up, size: 20),
            ],
          ),

          // Screen timeout
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.timer, size: 20),
                const SizedBox(width: 8),
                const Text('Screen timeout:'),
                const Spacer(),
                DropdownButton<int>(
                  value: _screenTimeout,
                  underline: const SizedBox(),
                  items: const [
                    DropdownMenuItem(value: 30, child: Text('30 sec')),
                    DropdownMenuItem(value: 60, child: Text('1 min')),
                    DropdownMenuItem(value: 120, child: Text('2 min')),
                    DropdownMenuItem(value: 300, child: Text('5 min')),
                    DropdownMenuItem(value: 600, child: Text('10 min')),
                  ],
                  onChanged: (v) {
                    if (v != null) _setScreenTimeout(v);
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
