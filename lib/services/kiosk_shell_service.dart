import '../database/dao/kiosk_shell_profile_dao.dart';
import '../domain/deployment/deployment_tier.dart';
import 'deployment_tier_policy_service.dart';

class KioskShellSnapshot {
  const KioskShellSnapshot({
    required this.userId,
    required this.role,
    required this.deploymentTier,
    required this.shellLabel,
    required this.activationStatus,
    required this.requiresManagedEnrollment,
    required this.enrollmentMode,
    required this.managedEnrollmentCompleted,
    required this.launcherLocked,
    required this.lockTaskEnabled,
    required this.appStoreBlocked,
    required this.socialMediaBlocked,
    required this.safeBrowserEnabled,
    required this.communicationMode,
    required this.gpsMode,
    required this.companionApps,
    required this.safeBrowserAllowlist,
    required this.quickActions,
    required this.supportContacts,
    this.safeBrowserHomeUrl,
    this.policyNotes,
  });

  final String userId;
  final String role;
  final DeploymentTier deploymentTier;
  final String shellLabel;
  final String activationStatus;
  final bool requiresManagedEnrollment;
  final String enrollmentMode;
  final bool managedEnrollmentCompleted;
  final bool launcherLocked;
  final bool lockTaskEnabled;
  final bool appStoreBlocked;
  final bool socialMediaBlocked;
  final bool safeBrowserEnabled;
  final String communicationMode;
  final String gpsMode;
  final List<String> companionApps;
  final List<String> safeBrowserAllowlist;
  final List<String> quickActions;
  final List<String> supportContacts;
  final String? safeBrowserHomeUrl;
  final String? policyNotes;

  bool get isKioskManaged => deploymentTier == DeploymentTier.kiosk;
}

class KioskShellService {
  static Future<KioskShellSnapshot> loadSnapshot(String userId) async {
    const deploymentTier = DeploymentTier.kiosk;
    const role = 'resident';
    final contract = DeploymentTierPolicyService.resolveForTier(
      deploymentTier,
      role: role,
    ).experienceContract;
    final profile = await KioskShellProfileDao.ensureProfile(
      userId,
      shellLabel: contract.displayName,
    );

    return KioskShellSnapshot(
      userId: userId,
      role: role,
      deploymentTier: deploymentTier,
      shellLabel: profile.shellLabel ?? contract.displayName,
      activationStatus: profile.activationStatus,
      requiresManagedEnrollment: contract.requiresManagedEnrollment,
      enrollmentMode: profile.enrollmentMode,
      managedEnrollmentCompleted: profile.managedEnrollmentCompleted,
      launcherLocked: profile.launcherLocked,
      lockTaskEnabled: profile.lockTaskEnabled,
      appStoreBlocked: profile.appStoreBlocked,
      socialMediaBlocked: profile.socialMediaBlocked,
      safeBrowserEnabled: profile.safeBrowserEnabled,
      communicationMode: profile.communicationMode,
      gpsMode: profile.gpsMode,
      companionApps: profile.companionApps,
      safeBrowserAllowlist: profile.safeBrowserAllowlist,
      quickActions: profile.quickActions,
      supportContacts: profile.supportContacts,
      safeBrowserHomeUrl: profile.safeBrowserHomeUrl,
      policyNotes: profile.policyNotes,
    );
  }
}
