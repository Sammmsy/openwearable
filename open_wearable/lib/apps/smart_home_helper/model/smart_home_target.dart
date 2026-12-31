/// The kinds of Home Assistant entities Smart Home Helper understands.
enum SmartHomeKind {
  light,
  switchDevice,
  fan,
  inputBoolean,
  scene,
  script,
  mediaPlayer,
  climate,
  cover,
  lock,
}

/// A normalized appliance fetched from the smart home backend.
class SmartHomeTarget {
  const SmartHomeTarget({
    required this.id,
    required this.name,
    required this.kind,
    this.isAvailable = true,
    this.isOn,
    this.level,
    this.minLevel,
    this.maxLevel,
    this.levelStep,
    this.levelUnit,
  });

  /// Home Assistant `entity_id`, e.g. `light.living_room`.
  final String id;

  /// Human-readable name shown in the UI and spoken aloud.
  final String name;

  final SmartHomeKind kind;

  /// False when Home Assistant reports the entity as `unavailable` or `unknown`.
  final bool isAvailable;

  /// On/off state. Null for kinds that do not have one, such as scenes.
  final bool? isOn;

  /// Current numeric level: brightness percent, volume percent,
  /// or target temperature.
  final double? level;

  /// Range and step for [level]; null when the kind has no level.
  final double? minLevel;
  final double? maxLevel;
  final double? levelStep;
  final String? levelUnit;
}
