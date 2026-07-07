import 'package:flutter/material.dart';

import '../services/android_kiosk_bridge_service.dart';
import '../services/app_catalog_service.dart';
import '../services/pin_service.dart';
import '../database/dao/kiosk_shell_profile_dao.dart';
import 'resident_shell_screen.dart';

class KioskSetupWizardScreen extends StatefulWidget {
  const KioskSetupWizardScreen({super.key, this.initialUserId});

  final String? initialUserId;

  @override
  State<KioskSetupWizardScreen> createState() => _KioskSetupWizardScreenState();
}

class _KioskSetupWizardScreenState extends State<KioskSetupWizardScreen> {
  int _currentStep = 0;
  final String _userId = 'kiosk_device';
  bool _loading = true;

  List<AppCatalogResult> _catalogResults = [];
  bool _scanningCatalog = false;
  final Set<String> _selectedApps = {};

  String? _selectedLabel;
  bool _dnsEnforced = true;
  String _safeBrowserHomeUrl = 'https://www.google.com';
  bool _safeBrowserEnabled = true;

  String _activationStatus = 'active';
  bool _lockTaskEnabled = true;
  bool _launcherLocked = false;
  bool _appStoreBlocked = true;
  bool _socialMediaBlocked = true;

  bool _adminEnrolled = false;
  bool _isDeviceOwner = false;
  dynamic _batchInstallDone = false;

  static const _stepTitles = [
    'App Catalog',
    'Safe Browser',
    'Shell Config',
    'Device Admin',
    'Review & Test',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final profile = await KioskShellProfileDao.getProfile(_userId);
      if (profile != null) {
        setState(() {
          _selectedApps.addAll(profile.companionApps);
          _safeBrowserHomeUrl =
              profile.safeBrowserHomeUrl ?? 'https://www.google.com';
          _safeBrowserEnabled = profile.safeBrowserEnabled;
          _activationStatus = profile.activationStatus;
          _lockTaskEnabled = profile.lockTaskEnabled;
          _launcherLocked = profile.launcherLocked;
          _appStoreBlocked = profile.appStoreBlocked;
          _socialMediaBlocked = profile.socialMediaBlocked;
        });
      }
    } catch (_) {}
    _checkAdminStatus();
    _checkDeviceOwnerStatus();
    setState(() => _loading = false);
  }

  Future<void> _checkDeviceOwnerStatus() async {
    try {
      final isOwner = await AndroidKioskBridgeService.isDeviceOwnerActive();
      setState(() => _isDeviceOwner = isOwner);
    } catch (_) {}
  }

  Future<void> _checkAdminStatus() async {
    try {
      final status = await AndroidKioskBridgeService.getDeviceAdminStatus();
      setState(
        () => _adminEnrolled = (status['isAdminActive'] as bool?) ?? false,
      );
      final caps = await AndroidKioskBridgeService.getCapabilities();
      setState(() => _adminEnrolled = _adminEnrolled || caps.isAdminActive);
    } catch (_) {}
  }

  Future<void> _scanCatalog() async {
    setState(() => _scanningCatalog = true);
    try {
      final results = await AppCatalogService.scanCatalog(
        scanFunc: AndroidKioskBridgeService.scanInstalledPackages,
        scanByIntentFunc: AndroidKioskBridgeService.scanByIntent,
      );
      final nativePackages =
          await AndroidKioskBridgeService.resolveNativeAppPackages();
      if (!mounted) return;
      final sel = <String>{};
      for (final r in results) {
        if (r.isInstalled || r.entry.essential) sel.add(r.entry.packageName);
      }
      for (final pkg in nativePackages.values) {
        sel.add(pkg);
      }
      setState(() {
        _catalogResults = results;
        _scanningCatalog = false;
        if (_selectedApps.isEmpty) _selectedApps.addAll(sel);
      });
    } catch (e) {
      setState(() => _scanningCatalog = false);
    }
  }

  Future<void> _enforceDns() async {
    try {
      await AndroidKioskBridgeService.enforcePrivateDns();
      setState(() => _dnsEnforced = true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('DNS filter enforced — AdGuard Family active'),
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _saveAndImplement() async {
    final profile = await KioskShellProfileDao.ensureProfile(
      _userId,
      shellLabel: _selectedLabel ?? 'Hope Kiosk',
    );
    final now = DateTime.now().millisecondsSinceEpoch;
    final merged = profile.copyWith(
      shellLabel: _selectedLabel ?? 'Hope Kiosk',
      activationStatus: _activationStatus,
      lockTaskEnabled: _lockTaskEnabled,
      launcherLocked: _launcherLocked,
      appStoreBlocked: _appStoreBlocked,
      socialMediaBlocked: _socialMediaBlocked,
      safeBrowserEnabled: _safeBrowserEnabled,
      safeBrowserHomeUrl: _safeBrowserHomeUrl,
      companionApps: _selectedApps.toList()..sort(),
      safeBrowserAllowlist: AppCatalogService.defaultSafeBrowserAllowlist,
      updatedAt: now,
      activatedBy: 'wizard',
      activatedAt: now,
    );
    await KioskShellProfileDao.upsert(merged);
    await _enforceDns();

    if (_lockTaskEnabled) {
      final allowedPkgs = _selectedApps.toList();
      allowedPkgs.add('com.android.settings');
      try {
        final native =
            await AndroidKioskBridgeService.resolveNativeAppPackages();
        for (final pkg in native.values) {
          if (!allowedPkgs.contains(pkg)) allowedPkgs.add(pkg);
        }
      } catch (_) {}
      await AndroidKioskBridgeService.updateLockTaskPackages(allowedPkgs);
      if (_isDeviceOwner) {
        await AndroidKioskBridgeService.lockdownFullDeviceOwner();
      } else {
        await AndroidKioskBridgeService.lockKioskFull();
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kiosk configured and locked down!')),
    );
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const ResidentShellScreen()),
      (_) => false,
    );
  }

  Future<void> _guidedInstallOneByOne() async {
    final missing = _catalogResults
        .where(
          (r) => !r.isInstalled && _selectedApps.contains(r.entry.packageName),
        )
        .toList();
    if (missing.isEmpty) return;

    for (var i = 0; i < missing.length; i++) {
      final app = missing[i];
      var success = false;
      if (_isDeviceOwner) {
        final manifestPkg = manifestPkgs[app.entry.packageName];
        final url = manifestPkg != null
            ? 'http://192.168.68.100:8000/apps/$manifestPkg'
            : null;
        if (url != null) {
          setState(
            () => _batchInstallDone = 'Installing ${app.entry.displayName}...',
          );
          final result = await AndroidKioskBridgeService.silentInstallApk(
            url,
            packageName: app.entry.packageName,
          );
          success = result['success'] == true;
        }
      }
      if (success) {
        _showSnack('${app.entry.displayName} installed silently');
        await Future.delayed(const Duration(milliseconds: 500));
        continue;
      }
      final shouldContinue = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: Text('Install ${app.entry.displayName}'),
          content: Text(
            'App ${i + 1} of ${missing.length}\n\n${app.entry.displayName} needs to be installed.\n\nTap "Open Play Store" to install, then return and tap "Next" to continue.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Skip'),
            ),
            FilledButton(
              onPressed: () async {
                await AndroidKioskBridgeService.openManagedUrl(
                  app.entry.marketUrl,
                );
              },
              child: const Text('Open Play Store'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(backgroundColor: Colors.green),
              child: const Text('Next'),
            ),
          ],
        ),
      );
      if (shouldContinue == false) break;
    }
    setState(() => _batchInstallDone = true);
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  void _startBatchInstall() => _guidedInstallOneByOne();

  static const Map<String, String> manifestPkgs = {
    'com.spotify.music': 'spotify.apk',
    'com.duolingo': 'duolingo.apk',
    'org.khanacademy.android': 'khanacademy.apk',
    'com.google.android.youtube': 'youtube.apk',
    'com.sirma.mobile.bible.android': 'bible.apk',
    'com.amazon.kindle': 'kindle.apk',
    'com.indeed.android.jobsearch': 'indeed.apk',
    'com.linkedin.android': 'linkedin.apk',
    'com.easybrain.sudoku': 'sudoku.apk',
    'com.solitairestudio': 'solitaire.apk',
    'com.easybrain.brain': 'braintraining.apk',
    'com.google.android.apps.weather': 'weather.apk',
    'com.google.android.apps.nbu.files': 'files.apk',
  };

  void _reScanAfterInstall() {
    setState(() => _batchInstallDone = false);
    _scanCatalog();
  }

  void _testKiosk() => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const ResidentShellScreen()));

  Future<void> _deactivateKiosk() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Deactivate Kiosk?'),
        content: const Text(
          'This will remove DNS enforcement, set profile to draft, and stop any active lock task.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      // FIRST: stop the actual Android lockdown (lock task, immersive, input blocks, status bar, keyguard)
      await AndroidKioskBridgeService.disableKioskLockdown();
      final profile = await KioskShellProfileDao.getProfile(_userId);
      if (profile != null) {
        await KioskShellProfileDao.upsert(
          profile.copyWith(
            activationStatus: 'draft',
            lockTaskEnabled: false,
            launcherLocked: false,
            updatedAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Kiosk deactivated.')));
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const ResidentShellScreen()),
        (_) => false,
      );
    } catch (e) {
      _showError('Deactivation failed: $e');
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _openManualConfig() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            _DeploymentTabsScreen(initialUserId: widget.initialUserId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hope Kiosk Setup Wizard'),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          TextButton(
            onPressed: _openManualConfig,
            child: const Text('Manual Config'),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 72,
            child: Row(
              children: List.generate(_stepTitles.length, (i) {
                final active = i == _currentStep;
                final done = i < _currentStep;
                return Expanded(
                  child: GestureDetector(
                    onTap: done ? () => setState(() => _currentStep = i) : null,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: active
                              ? 15
                              : done
                              ? 13
                              : 12,
                          backgroundColor: active
                              ? Theme.of(context).colorScheme.primary
                              : done
                              ? Colors.green
                              : Colors.grey.shade300,
                          child: done
                              ? const Icon(
                                  Icons.check,
                                  size: 14,
                                  color: Colors.white,
                                )
                              : Text(
                                  '${i + 1}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: active
                                        ? Colors.white
                                        : Colors.grey.shade600,
                                  ),
                                ),
                        ),
                        Text(
                          _stepTitles[i],
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: active
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: active
                                ? Theme.of(context).colorScheme.primary
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _buildStep()),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                if (_currentStep > 0)
                  OutlinedButton(
                    onPressed: () => setState(() => _currentStep--),
                    child: const Text('Back'),
                  )
                else
                  const SizedBox(width: 80),
                const Spacer(),
                if (_currentStep < _stepTitles.length - 1)
                  FilledButton(
                    onPressed: () => setState(() => _currentStep++),
                    child: const Text('Next'),
                  )
                else
                  FilledButton.icon(
                    onPressed: _saveAndImplement,
                    icon: const Icon(Icons.check_circle, size: 18),
                    label: const Text('Implement'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep() {
    switch (_currentStep) {
      case 0:
        return _buildAppCatalogStep();
      case 1:
        return _buildSafeBrowserStep();
      case 2:
        return _buildShellConfigStep();
      case 3:
        return _buildDeviceAdminStep();
      case 4:
        return _buildReviewStep();
      default:
        return const SizedBox();
    }
  }

  // ─── Step 0: App Catalog ─────────────────────────────────────────────────
  Widget _buildAppCatalogStep() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Select Apps for Kiosk',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'We scan your device and suggest apps by category. Check the ones you want available to residents.',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 16),
          if (_catalogResults.isEmpty)
            Expanded(
              child: Center(
                child: _scanningCatalog
                    ? const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 12),
                          Text('Scanning installed apps...'),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Tap to detect apps on this device.'),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _scanCatalog,
                            icon: const Icon(Icons.search, size: 18),
                            label: const Text('Scan Device'),
                          ),
                        ],
                      ),
              ),
            )
          else
            Expanded(
              child: Column(
                children: [
                  Row(
                    children: [
                      ActionChip(
                        label: const Text('All'),
                        onPressed: () => setState(
                          () => _selectedApps.addAll(
                            _catalogResults.map((r) => r.entry.packageName),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        label: const Text('Installed Only'),
                        onPressed: () => setState(
                          () => _selectedApps.addAll(
                            _catalogResults
                                .where((r) => r.isInstalled)
                                .map((r) => r.entry.packageName),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        label: const Text('Clear'),
                        onPressed: () => setState(() => _selectedApps.clear()),
                      ),
                      const Spacer(),
                      Text(
                        '${_selectedApps.length} selected',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                  if (_catalogResults.any(
                    (r) =>
                        !r.isInstalled &&
                        _selectedApps.contains(r.entry.packageName),
                  ))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: SizedBox(
                        width: double.infinity,
                        child: _batchInstallDone
                            ? FilledButton.icon(
                                onPressed: _reScanAfterInstall,
                                icon: const Icon(Icons.refresh, size: 18),
                                label: Text(
                                  'Re-scan After Installing (${_catalogResults.where((r) => !r.isInstalled && _selectedApps.contains(r.entry.packageName)).length} still missing)',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.blue,
                                ),
                              )
                            : FilledButton.icon(
                                onPressed: _startBatchInstall,
                                icon: const Icon(Icons.download, size: 18),
                                label: Text(
                                  'Download Missing Apps (${_catalogResults.where((r) => !r.isInstalled && _selectedApps.contains(r.entry.packageName)).length})',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.deepOrange,
                                ),
                              ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: _catalogResults.length,
                      itemBuilder: (ctx, i) {
                        final r = _catalogResults[i];
                        final pkg = r.entry.packageName;
                        final sel = _selectedApps.contains(pkg);
                        return CheckboxListTile(
                          dense: true,
                          value: sel,
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _selectedApps.add(pkg);
                            } else {
                              _selectedApps.remove(pkg);
                            }
                          }),
                          title: Text(
                            r.entry.displayName,
                            style: const TextStyle(fontSize: 13),
                          ),
                          subtitle: Text(
                            pkg,
                            style: const TextStyle(fontSize: 10),
                            maxLines: 1,
                          ),
                          secondary: r.isInstalled
                              ? Icon(
                                  Icons.check_circle,
                                  color: Colors.green.shade600,
                                  size: 20,
                                )
                              : Icon(
                                  Icons.download,
                                  color: Colors.orange.shade600,
                                  size: 20,
                                ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ─── Step 1: Safe Browser ────────────────────────────────────────────────
  Widget _buildSafeBrowserStep() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Safe Browser Setup',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'DNS-filtered browsing blocks adult content, malware, gambling, VPNs, and social media at the network level.',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),
          Card(
            color: _dnsEnforced ? Colors.green.shade50 : Colors.orange.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    _dnsEnforced ? Icons.shield : Icons.warning_amber,
                    color: _dnsEnforced
                        ? Colors.green.shade700
                        : Colors.orange.shade700,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _dnsEnforced
                              ? 'DNS Protection Active'
                              : 'DNS Not Enforced',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _dnsEnforced
                                ? Colors.green.shade700
                                : Colors.orange.shade700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _dnsEnforced
                              ? 'AdGuard Family DNS is filtering content on all networks.'
                              : 'Tap "Enforce DNS" to activate family-safe filtering.',
                          style: TextStyle(
                            fontSize: 12,
                            color: _dnsEnforced
                                ? Colors.green.shade600
                                : Colors.orange.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!_dnsEnforced)
                    FilledButton(
                      onPressed: _enforceDns,
                      child: const Text('Enforce DNS'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: TextEditingController(text: _safeBrowserHomeUrl),
            onChanged: (v) => _safeBrowserHomeUrl = v,
            decoration: const InputDecoration(
              labelText: 'Home Page URL',
              hintText: 'https://www.google.com',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.home),
            ),
            keyboardType: TextInputType.url,
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            title: const Text('Enable Safe Browser'),
            subtitle: const Text('Residents can browse the web'),
            value: _safeBrowserEnabled,
            onChanged: (v) => setState(() => _safeBrowserEnabled = v),
          ),
        ],
      ),
    );
  }

  // ─── Step 2: Shell Config ────────────────────────────────────────────────
  Widget _buildShellConfigStep() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: ListView(
        children: [
          const Text(
            'Shell Configuration',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Configure the kiosk behavior and lockdown settings.',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: TextEditingController(
              text: _selectedLabel ?? 'Hope Kiosk',
            ),
            onChanged: (v) => _selectedLabel = v.isEmpty ? null : v,
            decoration: const InputDecoration(
              labelText: 'Shell Label',
              hintText: 'Hope Kiosk',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.label),
            ),
          ),
          const SizedBox(height: 16),
          _buildToggle(
            'Lock Task Mode',
            'Prevents exiting the kiosk (pins app to screen)',
            _lockTaskEnabled,
            Icons.lock,
            (v) => setState(() => _lockTaskEnabled = v),
          ),
          _buildToggle(
            'Lock Launcher',
            'Prevents changing default home app',
            _launcherLocked,
            Icons.home,
            (v) => setState(() => _launcherLocked = v),
          ),
          _buildToggle(
            'Block App Stores',
            'Blocks Google Play Store and Samsung Galaxy Store',
            _appStoreBlocked,
            Icons.store,
            (v) => setState(() => _appStoreBlocked = v),
          ),
          _buildToggle(
            'Block Social Media Apps',
            'Blocks Facebook, Instagram, TikTok, Snapchat, etc.',
            _socialMediaBlocked,
            Icons.people,
            (v) => setState(() => _socialMediaBlocked = v),
          ),
        ],
      ),
    );
  }

  Widget _buildToggle(
    String title,
    String subtitle,
    bool value,
    IconData icon,
    ValueChanged<bool> onChanged,
  ) {
    return Card(
      child: SwitchListTile(
        title: Text(title),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        value: value,
        onChanged: onChanged,
        secondary: Icon(icon, color: value ? Colors.green : Colors.grey),
      ),
    );
  }

  // ─── Step 3: Device Admin ────────────────────────────────────────────────
  Widget _buildDeviceAdminStep() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: ListView(
        children: [
          const Text(
            'Device Admin Enrollment',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Device Admin enables the strongest kiosk protection.',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),
          Card(
            color: _adminEnrolled
                ? Colors.green.shade50
                : Colors.orange.shade50,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(
                    _adminEnrolled
                        ? Icons.admin_panel_settings
                        : Icons.admin_panel_settings_outlined,
                    size: 40,
                    color: _adminEnrolled
                        ? Colors.green.shade700
                        : Colors.orange.shade700,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _adminEnrolled
                              ? 'Device Admin: Active'
                              : 'Device Admin: Not Enrolled',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: _adminEnrolled
                                ? Colors.green.shade700
                                : Colors.orange.shade700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _adminEnrolled
                              ? 'Full escape protection is available.'
                              : 'Without Device Admin, the kiosk can be escaped via Back+Overview long-press.',
                          style: TextStyle(
                            fontSize: 12,
                            color: _adminEnrolled
                                ? Colors.green.shade600
                                : Colors.orange.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!_adminEnrolled) ...[
            const SizedBox(height: 24),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: () async {
                    await AndroidKioskBridgeService.openDeviceAdminEnrollment();
                    Future.delayed(
                      const Duration(seconds: 2),
                      () => _checkAdminStatus(),
                    );
                  },
                  icon: const Icon(Icons.admin_panel_settings),
                  label: const Text('Open Device Admin Enrollment'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(double.infinity, 52),
                  ),
                ),
              ],
            ),
          ],
          if (_adminEnrolled) ...[
            const SizedBox(height: 24),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: _checkAdminStatus,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh Status'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ─── Step 4: Review ──────────────────────────────────────────────────────
  Widget _buildReviewStep() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: ListView(
        children: [
          const Text(
            'Review & Test',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Review your configuration, then test or implement.',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.apps),
                      const SizedBox(width: 8),
                      const Text(
                        'Selected Apps',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      Text(
                        '${_selectedApps.length} apps',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                  const Divider(),
                  if (_selectedApps.isEmpty)
                    const Text(
                      'No apps selected',
                      style: TextStyle(fontStyle: FontStyle.italic),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: _selectedApps
                          .map(
                            (pkg) => Chip(
                              label: Text(
                                pkg,
                                style: const TextStyle(fontSize: 10),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          )
                          .toList(),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.public),
                      const SizedBox(width: 8),
                      const Text(
                        'Safe Browser',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      Icon(
                        _safeBrowserEnabled ? Icons.check_circle : Icons.cancel,
                        color: _safeBrowserEnabled ? Colors.green : Colors.red,
                      ),
                    ],
                  ),
                  const Divider(),
                  _reviewRow('Home Page', _safeBrowserHomeUrl),
                  _reviewRow(
                    'DNS Filter',
                    _dnsEnforced ? 'AdGuard Family' : 'Not enforced',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: _deactivateKiosk,
            icon: const Icon(Icons.exit_to_app, size: 18),
            label: const Text('Deactivate Kiosk'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Deactivate restores the profile to draft and removes lock settings.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _testKiosk,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Test Kiosk (Preview Shell)'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reviewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

// ─── Tabbed Manual Config ──────────────────────────────────────────────────
class _DeploymentTabsScreen extends StatefulWidget {
  const _DeploymentTabsScreen({this.initialUserId});
  final String? initialUserId;
  @override
  State<_DeploymentTabsScreen> createState() => _DeploymentTabsScreenState();
}

class _DeploymentTabsScreenState extends State<_DeploymentTabsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  static const _tabs = ['Apps', 'Browser', 'Shell', 'Actions', 'Admin'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manual Config'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) =>
                    KioskSetupWizardScreen(initialUserId: widget.initialUserId),
              ),
            );
          },
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: _tabs.map((t) => Tab(text: t)).toList(),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: _tabs
            .map(
              (t) => const _TabContent(
                icon: Icons.settings,
                title: 'Coming Soon',
                body: 'Use the Setup Wizard for now.',
              ),
            )
            .toList(),
      ),
    );
  }
}

class _TabContent extends StatelessWidget {
  const _TabContent({
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(icon, size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}
