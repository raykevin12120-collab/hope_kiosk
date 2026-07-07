enum DeploymentTier {
  standard,
  kiosk,
  institutionalSandbox,
  recoveryPhone,
  correctionsTablet;

  String get storageValue {
    switch (this) {
      case DeploymentTier.standard:
        return 'standard';
      case DeploymentTier.kiosk:
        return 'kiosk';
      case DeploymentTier.institutionalSandbox:
        return 'institutional_sandbox';
      case DeploymentTier.recoveryPhone:
        return 'recovery_phone';
      case DeploymentTier.correctionsTablet:
        return 'corrections_tablet';
    }
  }

  String get templateId {
    switch (this) {
      case DeploymentTier.standard:
        return 'base_portal';
      case DeploymentTier.kiosk:
        return 'kiosk_portal';
      case DeploymentTier.institutionalSandbox:
        return 'institutional_sandbox_portal';
      case DeploymentTier.recoveryPhone:
        return 'recovery_phone_portal';
      case DeploymentTier.correctionsTablet:
        return 'corrections_tablet_portal';
    }
  }

  bool get isRestrictedDevice => this != DeploymentTier.standard;

  static DeploymentTier fromStorage(String? rawValue) {
    final normalized = rawValue?.trim().toLowerCase();
    switch (normalized) {
      case 'kiosk':
      case 'managed_kiosk':
      case 'managed-kiosk':
      case 'tablet_kiosk':
      case 'tablet-kiosk':
        return DeploymentTier.kiosk;
      case 'institutional_sandbox':
      case 'institutional-sandbox':
      case 'institutionalsandbox':
      case 'inmate_profile':
      case 'inmate-profile':
      case 'inmateprofile':
        return DeploymentTier.institutionalSandbox;
      case 'recovery_phone':
      case 'recovery-phone':
      case 'recoveryphone':
        return DeploymentTier.recoveryPhone;
      case 'corrections_tablet':
      case 'corrections-tablet':
      case 'correctionstablet':
      case 'prison_tablet':
      case 'prison-tablet':
      case 'prisontablet':
        return DeploymentTier.correctionsTablet;
      default:
        return DeploymentTier.standard;
    }
  }
}
