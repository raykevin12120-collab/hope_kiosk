class KioskShellActionDescriptor {
  const KioskShellActionDescriptor({
    required this.raw,
    required this.label,
    required this.type,
    required this.target,
  });

  factory KioskShellActionDescriptor.parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return const KioskShellActionDescriptor(
        raw: '',
        label: '',
        type: 'cue',
        target: '',
      );
    }

    final separatorIndex = trimmed.indexOf('|');
    if (separatorIndex >= 0) {
      final label = trimmed.substring(0, separatorIndex).trim();
      final descriptor = trimmed.substring(separatorIndex + 1).trim();
      final parsed = _parseDescriptor(descriptor);
      return KioskShellActionDescriptor(
        raw: trimmed,
        label: label.isEmpty ? parsed.target : label,
        type: parsed.type,
        target: parsed.target,
      );
    }

    final parsed = _parseDescriptor(trimmed);
    return KioskShellActionDescriptor(
      raw: trimmed,
      label: trimmed,
      type: parsed.type,
      target: parsed.target,
    );
  }

  static ({String type, String target}) _parseDescriptor(String descriptor) {
    if (descriptor.startsWith('cue:')) {
      return (type: 'cue', target: descriptor.substring(4).trim());
    }
    if (descriptor.startsWith('app:')) {
      return (type: 'app', target: descriptor.substring(4).trim());
    }
    if (descriptor.startsWith('url:')) {
      return (type: 'url', target: descriptor.substring(4).trim());
    }
    return (type: 'cue', target: descriptor.trim());
  }

  final String raw;
  final String label;
  final String type;
  final String target;

  bool get isActionable => target.isNotEmpty;
}
