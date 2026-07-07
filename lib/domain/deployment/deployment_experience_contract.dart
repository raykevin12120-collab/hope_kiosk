import 'deployment_tier.dart';

class DeploymentExperienceContract {
  const DeploymentExperienceContract({
    required this.tier,
    required this.displayName,
    required this.summary,
    required this.syncModeLabel,
    required this.networkModeLabel,
    required this.companionAppPolicyLabel,
    required this.profileTransitionLabel,
    required this.requiresManagedEnrollment,
    required this.residentFacingShell,
    required this.allowsManagedCompanionApps,
    required this.allowsMessaging,
    required this.allowsPhoneDialer,
    required this.allowsGpsNavigation,
    required this.allowsSafeBrowser,
    required this.blocksSocialMedia,
    required this.blocksAppStore,
    required this.requiresIntranetGateway,
    required this.highlights,
  });

  final DeploymentTier tier;
  final String displayName;
  final String summary;
  final String syncModeLabel;
  final String networkModeLabel;
  final String companionAppPolicyLabel;
  final String profileTransitionLabel;
  final bool requiresManagedEnrollment;
  final bool residentFacingShell;
  final bool allowsManagedCompanionApps;
  final bool allowsMessaging;
  final bool allowsPhoneDialer;
  final bool allowsGpsNavigation;
  final bool allowsSafeBrowser;
  final bool blocksSocialMedia;
  final bool blocksAppStore;
  final bool requiresIntranetGateway;
  final List<String> highlights;
}
