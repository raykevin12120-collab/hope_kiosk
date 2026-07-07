import '../domain/deployment/deployment_experience_contract.dart';
import '../domain/deployment/deployment_tier.dart';

class DeploymentTierPolicy {
  const DeploymentTierPolicy({
    required this.tier,
    required this.templateId,
    required this.experienceContract,
  });

  final DeploymentTier tier;
  final String templateId;
  final DeploymentExperienceContract experienceContract;
}

class DeploymentTierPolicyService {
  static DeploymentTierPolicy resolveForTier(
    DeploymentTier tier, {
    String role = 'resident',
  }) {
    switch (tier) {
      case DeploymentTier.standard:
        return DeploymentTierPolicy(
          tier: tier,
          templateId: tier.templateId,
          experienceContract: _standardContract(),
        );
      case DeploymentTier.kiosk:
        return DeploymentTierPolicy(
          tier: tier,
          templateId: tier.templateId,
          experienceContract: _kioskContract(),
        );
      case DeploymentTier.institutionalSandbox:
        return DeploymentTierPolicy(
          tier: tier,
          templateId: tier.templateId,
          experienceContract: _institutionalSandboxContract(),
        );
      case DeploymentTier.recoveryPhone:
        return DeploymentTierPolicy(
          tier: tier,
          templateId: tier.templateId,
          experienceContract: _recoveryPhoneContract(),
        );
      case DeploymentTier.correctionsTablet:
        return DeploymentTierPolicy(
          tier: tier,
          templateId: tier.templateId,
          experienceContract: _correctionsTabletContract(),
        );
    }
  }

  static DeploymentExperienceContract _standardContract() {
    return const DeploymentExperienceContract(
      tier: DeploymentTier.standard,
      displayName: 'Standard Workspace',
      summary: 'Full program or staff workspace with normal app behavior.',
      syncModeLabel: 'Standard online sync',
      networkModeLabel: 'Normal managed network access',
      companionAppPolicyLabel: 'Outside this shell contract',
      profileTransitionLabel: 'Not deployment-constrained',
      requiresManagedEnrollment: false,
      residentFacingShell: false,
      allowsManagedCompanionApps: false,
      allowsMessaging: true,
      allowsPhoneDialer: true,
      allowsGpsNavigation: true,
      allowsSafeBrowser: true,
      blocksSocialMedia: false,
      blocksAppStore: false,
      requiresIntranetGateway: false,
      highlights: [
        'Full shell exposure by role',
        'No kiosk enforcement assumptions',
      ],
    );
  }

  static DeploymentExperienceContract _kioskContract() {
    return const DeploymentExperienceContract(
      tier: DeploymentTier.kiosk,
      displayName: 'Resident Kiosk Phone',
      summary:
          'House of Hope acts as the kiosk hub on a managed Android phone with approved companion apps and controlled daily-use surfaces.',
      syncModeLabel: 'Online sync with staged fallback',
      networkModeLabel: 'Managed network with allowlisted external flows',
      companionAppPolicyLabel: 'Approved companion apps assigned by policy',
      profileTransitionLabel:
          'Resident profile remains portable to student or alumni states',
      requiresManagedEnrollment: true,
      residentFacingShell: true,
      allowsManagedCompanionApps: true,
      allowsMessaging: true,
      allowsPhoneDialer: true,
      allowsGpsNavigation: true,
      allowsSafeBrowser: true,
      blocksSocialMedia: true,
      blocksAppStore: true,
      requiresIntranetGateway: false,
      highlights: [
        'In-app kiosk setup and management target',
        'Chat, caller, GPS, and safe browser are policy-managed',
        'No social media, store, or arbitrary installs',
      ],
    );
  }

  static DeploymentExperienceContract _institutionalSandboxContract() {
    return const DeploymentExperienceContract(
      tier: DeploymentTier.institutionalSandbox,
      displayName: 'Institutional Sandbox',
      summary:
          'Resident-only institutional deployment with stronger confinement, managed communication paths, and controlled network posture.',
      syncModeLabel: 'Delayed or staged sync by policy',
      networkModeLabel: 'Allowlisted network posture with gateway control',
      companionAppPolicyLabel: 'Only explicitly approved institutional apps',
      profileTransitionLabel:
          'Resident identity persists and can later relax into standard or alumni policy',
      requiresManagedEnrollment: true,
      residentFacingShell: true,
      allowsManagedCompanionApps: true,
      allowsMessaging: true,
      allowsPhoneDialer: false,
      allowsGpsNavigation: false,
      allowsSafeBrowser: false,
      blocksSocialMedia: true,
      blocksAppStore: true,
      requiresIntranetGateway: true,
      highlights: [
        'Controlled resident shell with stronger audit posture',
        'Communication flows stay policy-mediated',
        'No unrestricted browser, GPS, or app install path',
      ],
    );
  }

  static DeploymentExperienceContract _recoveryPhoneContract() {
    return const DeploymentExperienceContract(
      tier: DeploymentTier.recoveryPhone,
      displayName: 'Recovery Phone',
      summary:
          'Curated recovery-focused smartphone shell with simplified navigation and practical communication access.',
      syncModeLabel: 'Standard online sync',
      networkModeLabel: 'Managed internet access',
      companionAppPolicyLabel: 'Carefully chosen support app set',
      profileTransitionLabel: 'Resident profile remains portable',
      requiresManagedEnrollment: true,
      residentFacingShell: true,
      allowsManagedCompanionApps: true,
      allowsMessaging: true,
      allowsPhoneDialer: true,
      allowsGpsNavigation: true,
      allowsSafeBrowser: true,
      blocksSocialMedia: true,
      blocksAppStore: true,
      requiresIntranetGateway: false,
      highlights: [
        'Simplified formation-first shell',
        'Controlled but practical phone usage',
      ],
    );
  }

  static DeploymentExperienceContract _correctionsTabletContract() {
    return const DeploymentExperienceContract(
      tier: DeploymentTier.correctionsTablet,
      displayName: 'Corrections Tablet',
      summary:
          'Rockchip-class inmate deployment with intranet-compatible sandboxing, staged sync, and resident-only shell assignment.',
      syncModeLabel: 'Staged sync and supervised relay',
      networkModeLabel: 'Prison intranet or firewall-gated allowlist only',
      companionAppPolicyLabel: 'Only explicitly assigned prison-safe apps',
      profileTransitionLabel:
          'Inmate profile should transition to resident, student, or alumni policy on release',
      requiresManagedEnrollment: true,
      residentFacingShell: true,
      allowsManagedCompanionApps: true,
      allowsMessaging: false,
      allowsPhoneDialer: false,
      allowsGpsNavigation: false,
      allowsSafeBrowser: false,
      blocksSocialMedia: true,
      blocksAppStore: true,
      requiresIntranetGateway: true,
      highlights: [
        'Resident-only shell on controlled hardware',
        'No arbitrary browsing or unmanaged exports',
        'Profile continuity across release transitions',
      ],
    );
  }
}
