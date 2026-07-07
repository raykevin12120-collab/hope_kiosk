import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../database/dao/kiosk_shell_profile_dao.dart';
import '../services/android_kiosk_bridge_service.dart';
import '../services/app_catalog_service.dart';
import '../services/kiosk_shell_service.dart';
import '../services/pin_service.dart';

class DeploymentManagerScreen extends StatefulWidget {
  const DeploymentManagerScreen({super.key, this.initialUserId});

  final String? initialUserId;

  @override
  State<DeploymentManagerScreen> createState() =>
      _DeploymentManagerScreenState();
}

class _DeploymentManagerScreenState extends State<DeploymentManagerScreen> {
  final TextEditingController _shellLabelController = TextEditingController();
  final TextEditingController _safeBrowserHomeUrlController =
      TextEditingController();
  final TextEditingController _companionAppsController =
      TextEditingController();
  final TextEditingController _safeBrowserAllowlistController =
      TextEditingController();
  final TextEditingController _quickActionsController = TextEditingController();
  final TextEditingController _supportContactsController =
      TextEditingController();
  final TextEditingController _policyNotesController = TextEditingController();

  String? _selectedUserId;
  AndroidKioskCapabilitySnapshot _androidCapabilities =
      AndroidKioskCapabilitySnapshot.unsupported();
  bool _androidBusy = false;
  bool _loading = false;
  bool _savingShell = false;
  bool _deactivating = false;
  String? _androidStatusMessage;
  String _activationStatus = 'draft';
  String _enrollmentMode = 'managed_enrollment_required';
  String _communicationMode = 'managed';
  String _gpsMode = 'managed';
  bool _managedEnrollmentCompleted = false;
  bool _launcherLocked = false;
  bool _lockTaskEnabled = false;
  bool _appStoreBlocked = true;
  bool _socialMediaBlocked = true;
  bool _safeBrowserEnabled = true;

  // App Catalog state
  List<AppCatalogResult> _catalogResults = const <AppCatalogResult>[];
  bool _scanningCatalog = false;
  final Set<String> _selectedCatalogPackages = <String>{};

  static const String _defaultUserId = 'kiosk_device';

  @override
  void initState() {
    super.initState();
    _selectedUserId = widget.initialUserId ?? _defaultUserId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _init();
    });
  }

  Future<void> _init() async {
    await _loadShellProfile(_selectedUserId!);
    await _loadAndroidCapabilities();
  }

  @override
  void dispose() {
    _shellLabelController.dispose();
    _safeBrowserHomeUrlController.dispose();
    _companionAppsController.dispose();
    _safeBrowserAllowlistController.dispose();
    _quickActionsController.dispose();
    _supportContactsController.dispose();
    _policyNotesController.dispose();
    super.dispose();
  }

  Future<void> _loadShellProfile(String userId) async {
    setState(() => _loading = true);
    try {
      final snapshot = await KioskShellService.loadSnapshot(userId);
      if (!mounted) return;

      setState(() {
        _shellLabelController.text = snapshot.shellLabel;
        _safeBrowserHomeUrlController.text = snapshot.safeBrowserHomeUrl ?? '';
        _companionAppsController.text = snapshot.companionApps.join('\n');
        _safeBrowserAllowlistController.text = snapshot.safeBrowserAllowlist
            .join('\n');
        _quickActionsController.text = snapshot.quickActions.join('\n');
        _supportContactsController.text = snapshot.supportContacts.join('\n');
        _policyNotesController.text = snapshot.policyNotes ?? '';
        _activationStatus = snapshot.activationStatus;
        _enrollmentMode = snapshot.enrollmentMode;
        _communicationMode = snapshot.communicationMode;
        _gpsMode = snapshot.gpsMode;
        _managedEnrollmentCompleted = snapshot.managedEnrollmentCompleted;
        _launcherLocked = snapshot.launcherLocked;
        _lockTaskEnabled = snapshot.lockTaskEnabled;
        _appStoreBlocked = snapshot.appStoreBlocked;
        _socialMediaBlocked = snapshot.socialMediaBlocked;
        _safeBrowserEnabled = snapshot.safeBrowserEnabled;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showError('Failed to load shell profile: $error');
    }
  }

  Future<void> _saveShellSetup() async {
    final userId = _selectedUserId;
    if (userId == null) return;

    setState(() => _savingShell = true);
    try {
      final existing = await KioskShellProfileDao.ensureProfile(
        userId,
        shellLabel: _shellLabelController.text.trim().isEmpty
            ? 'Resident Kiosk Phone'
            : _shellLabelController.text.trim(),
      );
      final isActivatingNow =
          _activationStatus == 'active' && existing.activatedAt == null;
      final now = DateTime.now().millisecondsSinceEpoch;
      final activatedAt = _activationStatus == 'active'
          ? (isActivatingNow ? now : existing.activatedAt)
          : null;

      final merged = existing.copyWith(
        shellLabel: _shellLabelController.text.trim().isEmpty
            ? null
            : _shellLabelController.text.trim(),
        activationStatus: _activationStatus,
        enrollmentMode: _enrollmentMode,
        managedEnrollmentCompleted: _managedEnrollmentCompleted,
        launcherLocked: _launcherLocked,
        lockTaskEnabled: _lockTaskEnabled,
        appStoreBlocked: _appStoreBlocked,
        socialMediaBlocked: _socialMediaBlocked,
        communicationMode: _communicationMode,
        gpsMode: _gpsMode,
        safeBrowserEnabled: _safeBrowserEnabled,
        safeBrowserHomeUrl: _safeBrowserHomeUrlController.text.trim().isEmpty
            ? null
            : _safeBrowserHomeUrlController.text.trim(),
        companionApps: _splitLines(_companionAppsController.text),
        safeBrowserAllowlist: _splitLines(_safeBrowserAllowlistController.text),
        quickActions: _splitLines(_quickActionsController.text),
        supportContacts: _splitLines(_supportContactsController.text),
        policyNotes: _policyNotesController.text.trim().isEmpty
            ? null
            : _policyNotesController.text.trim(),
        activatedBy: isActivatingNow ? 'kiosk_admin' : existing.activatedBy,
        activatedAt: activatedAt,
        updatedAt: now,
      );

      await KioskShellProfileDao.upsert(merged);

      if (!mounted) return;
      setState(() => _savingShell = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Kiosk shell setup saved.')));
    } catch (error) {
      if (!mounted) return;
      setState(() => _savingShell = false);
      _showError('Failed to save shell setup: $error');
    }
  }

  Future<void> _loadAndroidCapabilities() async {
    final snapshot = await AndroidKioskBridgeService.getCapabilities();
    if (!mounted) return;
    setState(() => _androidCapabilities = snapshot);
  }

  List<String> _splitLines(String text) {
    return text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
  }

  List<String> _approvedCompanionPackages() {
    return _splitLines(_companionAppsController.text);
  }

  Future<void> _runAndroidCommand(
    Future<dynamic> Function() command, {
    String? successMessage,
  }) async {
    setState(() {
      _androidBusy = true;
      _androidStatusMessage = null;
    });
    try {
      final result = await command();
      if (!mounted) return;
      setState(() {
        _androidBusy = false;
        _androidStatusMessage = successMessage ?? 'Command completed ($result)';
      });
      await _loadAndroidCapabilities();
      if (mounted && successMessage != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _androidBusy = false;
        _androidStatusMessage = 'Android kiosk action failed: $error';
      });
      _showError('Android kiosk action failed: $error');
    }
  }

  Future<void> _applyManagedKioskPolicy() async {
    setState(() {
      _androidBusy = true;
      _androidStatusMessage = null;
    });
    try {
      final result = await AndroidKioskBridgeService.applyManagedKioskPolicy(
        allowedPackages: _approvedCompanionPackages(),
        blockAppStore: _appStoreBlocked,
        blockSocialMedia: _socialMediaBlocked,
      );
      if (!mounted) return;
      final message = result.applied
          ? 'Policy applied. ${result.allowedPackages.length} packages allowlisted.'
          : 'Policy not applied: ${result.reason}';
      setState(() {
        _androidBusy = false;
        _androidStatusMessage = message;
      });
      await _loadAndroidCapabilities();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _androidBusy = false;
        _androidStatusMessage = 'Policy failed: $error';
      });
      _showError('Managed kiosk policy failed: $error');
    }
  }

  // ─── Export / Import ────────────────────────────────────────────────────

  Future<void> _exportProfile() async {
    try {
      final profile = await KioskShellProfileDao.getProfile(_selectedUserId!);
      if (profile == null) {
        _showError('No profile to export.');
        return;
      }
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/hope_kiosk_profile.json');
      final json = jsonEncode(profile.toMap());
      await file.writeAsString(json);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profile exported to ${file.path}')),
      );
    } catch (error) {
      _showError('Export failed: $error');
    }
  }

  Future<void> _importProfile() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/hope_kiosk_profile.json');
      if (!await file.exists()) {
        _showError('No profile file found at ${file.path}');
        return;
      }
      final json = await file.readAsString();
      final map = jsonDecode(json) as Map<String, dynamic>;
      final imported = KioskShellProfile.fromMap(map);

      // Override user ID to current device
      final merged = KioskShellProfile(
        userId: _selectedUserId!,
        syncId: imported.syncId,
        shellLabel: imported.shellLabel,
        activationStatus: imported.activationStatus,
        enrollmentMode: imported.enrollmentMode,
        managedEnrollmentCompleted: imported.managedEnrollmentCompleted,
        launcherLocked: imported.launcherLocked,
        lockTaskEnabled: imported.lockTaskEnabled,
        appStoreBlocked: imported.appStoreBlocked,
        socialMediaBlocked: imported.socialMediaBlocked,
        communicationMode: imported.communicationMode,
        gpsMode: imported.gpsMode,
        safeBrowserEnabled: imported.safeBrowserEnabled,
        safeBrowserHomeUrl: imported.safeBrowserHomeUrl,
        companionApps: imported.companionApps,
        safeBrowserAllowlist: imported.safeBrowserAllowlist,
        quickActions: imported.quickActions,
        supportContacts: imported.supportContacts,
        policyNotes: imported.policyNotes,
        activatedBy: imported.activatedBy,
        activatedAt: imported.activatedAt,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      );
      await KioskShellProfileDao.upsert(merged);
      await _loadShellProfile(_selectedUserId!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile imported successfully.')),
      );
    } catch (error) {
      _showError('Import failed: $error');
    }
  }

  // ─── Deactivate / Restore ────────────────────────────────────────────────

  Future<void> _deactivateKiosk() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Deactivate Kiosk?'),
        content: const Text(
          'This will stop lock task, remove device admin, and clear '
          'Hope Kiosk as the default home app. The phone will return to '
          'normal operation. All profile data is preserved.',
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

    if (confirm != true) return;

    // Require PIN again
    final pin = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Confirm Admin PIN'),
          content: TextField(
            controller: controller,
            obscureText: true,
            maxLength: 6,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Enter PIN to confirm',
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
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );

    if (pin == null || pin.isEmpty) return;
    final ok = await PinService.verifyPin(pin);
    if (!ok) {
      _showError('Incorrect PIN.');
      return;
    }

    setState(() => _deactivating = true);
    try {
      // 1. Stop lock task
      await AndroidKioskBridgeService.stopLockTaskMode();

      // 2. Remove device admin (opens system settings)
      await AndroidKioskBridgeService.openSecuritySettings();

      // 3. Update profile to draft
      final profile = await KioskShellProfileDao.getProfile(_selectedUserId!);
      if (profile != null) {
        final updated = profile.copyWith(
          activationStatus: 'draft',
          lockTaskEnabled: false,
          launcherLocked: false,
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        );
        await KioskShellProfileDao.upsert(updated);
      }

      setState(() => _deactivating = false);

      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Deactivation Complete'),
          content: const Text(
            'Lock task has been stopped. To fully restore the phone:\n\n'
            '1. Go to Settings → Security → Device Admin and deactivate Hope Kiosk\n'
            '2. Go to Settings → Apps → Default Apps and clear Hope Kiosk as home\n'
            '3. Uninstall Hope Kiosk if desired\n\n'
            'All profile data remains preserved in the app.',
          ),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
              },
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (error) {
      setState(() => _deactivating = false);
      _showError('Deactivation error: $error');
    }
  }

  // ─── Change PIN ──────────────────────────────────────────────────────────

  Future<void> _changePin() async {
    final oldPin = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Current PIN'),
          content: TextField(
            controller: controller,
            obscureText: true,
            maxLength: 6,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Enter current PIN',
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
              child: const Text('Next'),
            ),
          ],
        );
      },
    );

    if (oldPin == null || oldPin.isEmpty) return;
    if (!await PinService.verifyPin(oldPin)) {
      _showError('Incorrect current PIN.');
      return;
    }

    final newPin = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('New PIN'),
          content: TextField(
            controller: controller,
            obscureText: true,
            maxLength: 6,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Enter new 6-digit PIN',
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
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (newPin == null || newPin.isEmpty || newPin.length != 6) {
      _showError('PIN must be exactly 6 digits.');
      return;
    }

    await PinService.setPin(newPin);
    _showError('PIN changed successfully.');
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ─── App Catalog ─────────────────────────────────────────────────────────

  Future<void> _scanAppCatalog() async {
    setState(() => _scanningCatalog = true);
    try {
      final results = await AppCatalogService.scanCatalog(
        scanFunc: AndroidKioskBridgeService.scanInstalledPackages,
      );
      if (!mounted) return;
      setState(() {
        _catalogResults = results;
        _scanningCatalog = false;
        // Auto-select all installed essential apps
        for (final r in results) {
          if (r.isInstalled || r.entry.essential) {
            _selectedCatalogPackages.add(r.entry.packageName);
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _scanningCatalog = false);
      _showError('Catalog scan failed: $e');
    }
  }

  void _applyCatalogToCompanionApps() {
    _companionAppsController.text = (_selectedCatalogPackages.toList()..sort())
        .join('\n');
    // Also pre-populate Safe Browser allowlist with defaults if empty
    if (_safeBrowserAllowlistController.text.trim().isEmpty) {
      _safeBrowserAllowlistController.text = AppCatalogService
          .defaultSafeBrowserAllowlist
          .join('\n');
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Applied ${_selectedCatalogPackages.length} apps to companion list.',
        ),
      ),
    );
  }

  void _selectAllCatalog() {
    setState(() {
      _selectedCatalogPackages.addAll(
        _catalogResults.map((r) => r.entry.packageName),
      );
    });
  }

  void _deselectAllCatalog() {
    setState(() => _selectedCatalogPackages.clear());
  }

  int get _catalogInstalledCount =>
      _catalogResults.where((r) => r.isInstalled).length;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hope Kiosk Manager')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hope Kiosk Manager'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          if (_androidStatusMessage != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Chip(
                label: Text(
                  _androidStatusMessage!,
                  style: const TextStyle(fontSize: 11),
                ),
                backgroundColor: _androidBusy
                    ? theme.colorScheme.primary.withAlpha(40)
                    : theme.colorScheme.secondary.withAlpha(40),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Header
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Kiosk Deployment Manager',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Configure shell, manage device policies, deactivate or export.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Device ID: ${_selectedUserId ?? "(none)"}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Quick actions row
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _changePin,
                  icon: const Icon(Icons.lock_reset, size: 18),
                  label: const Text(
                    'Change PIN',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _exportProfile,
                  icon: const Icon(Icons.upload, size: 18),
                  label: const Text('Export', style: TextStyle(fontSize: 13)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _importProfile,
                  icon: const Icon(Icons.download, size: 18),
                  label: const Text('Import', style: TextStyle(fontSize: 13)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Android Capabilities
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Android Device Status',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: _loadAndroidCapabilities,
                        tooltip: 'Refresh',
                      ),
                    ],
                  ),
                  const Divider(),
                  _capRow(
                    'Device Owner',
                    _androidCapabilities.isDeviceOwnerApp,
                    Icons.shield,
                  ),
                  _capRow(
                    'Profile Owner',
                    _androidCapabilities.isProfileOwnerApp,
                    Icons.person,
                  ),
                  _capRow(
                    'Admin Active',
                    _androidCapabilities.isAdminActive,
                    Icons.admin_panel_settings,
                  ),
                  _capRow(
                    'Default Home',
                    _androidCapabilities.isDefaultHomeApp,
                    Icons.home,
                  ),
                  _capRow(
                    'Lock Task Permitted',
                    _androidCapabilities.isLockTaskPermitted,
                    Icons.lock,
                  ),
                  _capRow(
                    'In Lock Task',
                    _androidCapabilities.isInLockTaskMode,
                    Icons.lock_clock,
                  ),
                  _capRow(
                    'Provisioning Available',
                    _androidCapabilities.canOpenManagedProvisioning,
                    Icons.manage_accounts,
                  ),
                  _capRow(
                    'Package Suspension',
                    _androidCapabilities.supportsPackageSuspension,
                    Icons.block,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Android Actions
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Android Actions',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const Divider(),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _actionBtn(
                        'Enroll Admin',
                        Icons.admin_panel_settings,
                        () => _runAndroidCommand(
                          AndroidKioskBridgeService.openDeviceAdminEnrollment,
                          successMessage: 'Device admin enrollment opened.',
                        ),
                      ),
                      _actionBtn(
                        'Managed Provisioning',
                        Icons.manage_accounts,
                        () => _runAndroidCommand(
                          AndroidKioskBridgeService.openManagedProvisioning,
                          successMessage: 'Managed provisioning opened.',
                        ),
                      ),
                      _actionBtn(
                        'Security Settings',
                        Icons.security,
                        () => _runAndroidCommand(
                          AndroidKioskBridgeService.openSecuritySettings,
                          successMessage: 'Security settings opened.',
                        ),
                      ),
                      _actionBtn(
                        'Start Lock Task',
                        Icons.lock,
                        () => _runAndroidCommand(
                          AndroidKioskBridgeService.startLockTaskMode,
                          successMessage: 'Lock task mode activated.',
                        ),
                        color: theme.colorScheme.errorContainer,
                      ),
                      _actionBtn(
                        'Stop Lock Task',
                        Icons.lock_open,
                        () => _runAndroidCommand(
                          AndroidKioskBridgeService.stopLockTaskMode,
                          successMessage: 'Lock task mode deactivated.',
                        ),
                      ),
                      _actionBtn(
                        'Apply Kiosk Policy',
                        Icons.policy,
                        _applyManagedKioskPolicy,
                        color: theme.colorScheme.primaryContainer,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Shell Configuration
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Shell Configuration',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const Divider(),
                  TextField(
                    controller: _shellLabelController,
                    decoration: const InputDecoration(labelText: 'Shell Label'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _activationStatus,
                    decoration: const InputDecoration(
                      labelText: 'Activation Status',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'draft', child: Text('Draft')),
                      DropdownMenuItem(
                        value: 'staging',
                        child: Text('Staging'),
                      ),
                      DropdownMenuItem(
                        value: 'active',
                        child: Text('Active kiosk device'),
                      ),
                      DropdownMenuItem(
                        value: 'suspended',
                        child: Text('Suspended'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _activationStatus = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _enrollmentMode,
                    decoration: const InputDecoration(
                      labelText: 'Enrollment Mode',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'managed_enrollment_required',
                        child: Text('Managed enrollment required'),
                      ),
                      DropdownMenuItem(
                        value: 'device_admin_enrollment',
                        child: Text('Device admin enrollment'),
                      ),
                      DropdownMenuItem(
                        value: 'device_owner_provisioned',
                        child: Text('Device owner provisioned'),
                      ),
                      DropdownMenuItem(
                        value: 'managed_profile',
                        child: Text('Managed profile'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _enrollmentMode = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  _switchTile(
                    'Managed Enrollment Complete',
                    _managedEnrollmentCompleted,
                    (v) => setState(() => _managedEnrollmentCompleted = v),
                  ),
                  _switchTile(
                    'Lock Task Enabled',
                    _lockTaskEnabled,
                    (v) => setState(() => _lockTaskEnabled = v),
                    subtitle: _androidCapabilities.isLockTaskPermitted
                        ? 'Lock task is permitted on this device'
                        : 'Lock task must be permitted via device policy',
                  ),
                  _switchTile(
                    'Launcher Locked',
                    _launcherLocked,
                    (v) => setState(() => _launcherLocked = v),
                  ),
                  _switchTile(
                    'Block App Stores',
                    _appStoreBlocked,
                    (v) => setState(() => _appStoreBlocked = v),
                  ),
                  _switchTile(
                    'Block Social Media',
                    _socialMediaBlocked,
                    (v) => setState(() => _socialMediaBlocked = v),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Communication & Location
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Communication & Location',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const Divider(),
                  DropdownButtonFormField<String>(
                    initialValue: _communicationMode,
                    decoration: const InputDecoration(
                      labelText: 'Communication Mode',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'managed',
                        child: Text('Managed'),
                      ),
                      DropdownMenuItem(
                        value: 'unrestricted',
                        child: Text('Unrestricted'),
                      ),
                      DropdownMenuItem(
                        value: 'blocked',
                        child: Text('Blocked'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _communicationMode = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _gpsMode,
                    decoration: const InputDecoration(labelText: 'GPS Mode'),
                    items: const [
                      DropdownMenuItem(
                        value: 'managed',
                        child: Text('Managed'),
                      ),
                      DropdownMenuItem(
                        value: 'unrestricted',
                        child: Text('Unrestricted'),
                      ),
                      DropdownMenuItem(
                        value: 'blocked',
                        child: Text('Blocked'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _gpsMode = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  _switchTile(
                    'Safe Browser Enabled',
                    _safeBrowserEnabled,
                    (v) => setState(() => _safeBrowserEnabled = v),
                  ),
                  TextField(
                    controller: _safeBrowserHomeUrlController,
                    decoration: const InputDecoration(
                      labelText: 'Safe Browser Home URL',
                      hintText: 'https://google.com',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Companion Apps & Allowlist
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Companion Apps',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const Divider(),
                  TextField(
                    controller: _companionAppsController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Approved Companion App Packages',
                      hintText: 'com.example.app\ncom.another.package',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Safe Browser Allowlist',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const Divider(),
                  TextField(
                    controller: _safeBrowserAllowlistController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Allowed Browser URLs',
                      hintText: 'google.com\nwikipedia.org',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // App Catalog
          _buildAppCatalogCard(theme),

          const SizedBox(height: 16),

          // Quick Actions & Support
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Quick Actions & Support',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const Divider(),
                  Text(
                    'Format: Label|type:target\n'
                    'Types: cue:, app:, url:',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _quickActionsController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Quick Actions',
                      hintText:
                          'Call Staff|app:com.android.dialer\n'
                          'Web Portal|url:https://portal.example.com',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _supportContactsController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Support Contacts',
                      hintText: 'Staff On Call: 555-1234\nDirector: 555-5678',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _policyNotesController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Policy Notes',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Save
          ElevatedButton.icon(
            onPressed: _savingShell ? null : _saveShellSetup,
            icon: _savingShell
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save),
            label: Text(
              _savingShell ? 'Saving...' : 'Save Shell Configuration',
            ),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
            ),
          ),
          const SizedBox(height: 24),

          // Deactivate
          OutlinedButton.icon(
            onPressed: _deactivating ? null : _deactivateKiosk,
            icon: _deactivating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.exit_to_app),
            label: Text(
              _deactivating
                  ? 'Deactivating...'
                  : 'Deactivate Kiosk (Restore Phone)',
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              foregroundColor: theme.colorScheme.error,
            ),
          ),
          const SizedBox(height: 48),
        ],
      ),
    );
  }

  Widget _buildAppCatalogCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'App Catalog (Quick Setup)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (_catalogResults.isNotEmpty)
                  Text(
                    '$_catalogInstalledCount / ${_catalogResults.length} installed',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
            const Divider(),
            if (_scanningCatalog)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_catalogResults.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Column(
                    children: [
                      const Text(
                        'Scan this device to discover installed apps.',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _scanAppCatalog,
                        icon: const Icon(Icons.search, size: 18),
                        label: const Text('Scan Installed Apps'),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              // Select / Deselect + Apply buttons
              Row(
                children: [
                  TextButton(
                    onPressed: _selectAllCatalog,
                    child: const Text('Select All'),
                  ),
                  TextButton(
                    onPressed: _deselectAllCatalog,
                    child: const Text('Deselect All'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: _applyCatalogToCompanionApps,
                    icon: const Icon(Icons.checklist, size: 18),
                    label: Text('Apply (${_selectedCatalogPackages.length})'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Category tabs
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final cat in AppCatalogService.categories)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          label: Text(
                            cat.label,
                            style: const TextStyle(fontSize: 11),
                          ),
                          onPressed: () {},
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // App list with checkboxes
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 400),
                child: ListView.builder(
                  shrinkWrap: true,
                  physics: const ClampingScrollPhysics(),
                  itemCount: _catalogResults.length,
                  itemBuilder: (ctx, index) {
                    final result = _catalogResults[index];
                    final pkg = result.entry.packageName;
                    final selected = _selectedCatalogPackages.contains(pkg);
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 14,
                        backgroundColor: result.isInstalled
                            ? Colors.green.shade100
                            : Colors.grey.shade200,
                        child: Text(
                          result.entry.iconLetter,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: result.isInstalled
                                ? Colors.green.shade700
                                : Colors.grey.shade600,
                          ),
                        ),
                      ),
                      title: Text(
                        result.entry.displayName,
                        style: const TextStyle(fontSize: 13),
                      ),
                      subtitle: Text(
                        pkg,
                        style: const TextStyle(fontSize: 10),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 60,
                            height: 22,
                            decoration: BoxDecoration(
                              color: result.isInstalled
                                  ? Colors.green.shade50
                                  : Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: result.isInstalled
                                    ? Colors.green.shade300
                                    : Colors.orange.shade300,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                result.isInstalled ? 'Installed' : 'Missing',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: result.isInstalled
                                      ? Colors.green.shade700
                                      : Colors.orange.shade700,
                                ),
                              ),
                            ),
                          ),
                          Checkbox(
                            value: selected,
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  _selectedCatalogPackages.add(pkg);
                                } else {
                                  _selectedCatalogPackages.remove(pkg);
                                }
                              });
                            },
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      onTap: () {
                        setState(() {
                          if (selected) {
                            _selectedCatalogPackages.remove(pkg);
                          } else {
                            _selectedCatalogPackages.add(pkg);
                          }
                        });
                      },
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _actionBtn(
    String label,
    IconData icon,
    VoidCallback onPressed, {
    Color? color,
  }) {
    return ElevatedButton.icon(
      onPressed: _androidBusy ? null : onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label, style: const TextStyle(fontSize: 13)),
      style: ElevatedButton.styleFrom(backgroundColor: color),
    );
  }

  Widget _switchTile(
    String title,
    bool value,
    ValueChanged<bool> onChanged, {
    String? subtitle,
  }) {
    return SwitchListTile(
      title: Text(title),
      subtitle: subtitle != null ? Text(subtitle) : null,
      value: value,
      onChanged: onChanged,
      dense: true,
    );
  }

  Widget _capRow(String label, bool value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 18, color: value ? Colors.green : Colors.grey),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          Icon(
            value ? Icons.check_circle : Icons.cancel,
            color: value ? Colors.green : Colors.red.shade300,
            size: 18,
          ),
        ],
      ),
    );
  }
}
