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

  /// Builds a target from one entry of Home Assistant's `GET /api/states`. <br>
  /// Throws [FormatException] when the entry is malformed. <br>
  /// Returns `null` if the entity domain is not supported.
  static SmartHomeTarget? tryFromHomeAssistantState(Map<String, dynamic> json) {
    final entityId = json['entity_id'];
    if (entityId is! String || entityId.isEmpty) {
      throw FormatException(
        'entity_id must be a non-empty dot-separated string',
      );
    }

    final dot = entityId.indexOf('.');
    if (dot <= 0 || dot == entityId.length - 1) {
      throw FormatException('invalid entity_id ($entityId)');
    }

    final domain = entityId.substring(0, dot);
    final kind = kindForDomain(domain);
    if (kind == null) {
      return null;
    }

    final rawState = json['state'];
    if (rawState is! String || rawState.isEmpty) {
      throw FormatException('state must be a non-empty string');
    }

    final rawAttributes = json['attributes'];
    final attributes = rawAttributes is Map<String, dynamic>
        ? rawAttributes
        : const <String, dynamic>{};

    final rawName = attributes['friendly_name'];
    final name = rawName is String && rawName.trim().isNotEmpty
        ? rawName.trim()
        : entityId;

    final isAvailable = rawState != 'unavailable' && rawState != 'unknown';
    bool? isOn;

    switch (kind) {
      case SmartHomeKind.light:
      case SmartHomeKind.switchDevice:
      case SmartHomeKind.fan:
      case SmartHomeKind.inputBoolean:
        isOn = switch (rawState) { 'on' => true, 'off' => false, _ => null };
      case SmartHomeKind.scene:
      case SmartHomeKind.script:
        isOn = null;
      case SmartHomeKind.mediaPlayer:
        isOn = switch (rawState) {
          'playing' || 'paused' || 'idle' || 'buffering' || 'on' => true,
          'off' || 'standby' => false,
          _ => null
        };
      case SmartHomeKind.climate:
        isOn = switch (rawState) {
          'off' => false,
          'heat' ||
          'cool' ||
          'auto' ||
          'heat_cool' ||
          'dry' ||
          'fan_only' =>
            true,
          _ => null
        };
      case SmartHomeKind.cover:
        isOn = switch (rawState) {
          'open' || 'opening' => true,
          'closed' || 'closing' => false,
          _ => null
        };
      case SmartHomeKind.lock:
        isOn = switch (rawState) {
          'locked' || 'locking' => true,
          'unlocked' || 'unlocking' => false,
          _ => null
        };
    }

    double? level, minLevel, maxLevel, levelStep;
    String? levelUnit;

    switch (kind) {
      case SmartHomeKind.light:
        double? brightness = _asDouble(attributes['brightness']);
        if (brightness != null) {
          level = (brightness / 255 * 100).clamp(0, 100).toDouble();
          minLevel = 0;
          maxLevel = 100;
          levelStep = 1;
          levelUnit = '%';
        }
      case SmartHomeKind.mediaPlayer:
        double? volume = _asDouble(attributes['volume_level']);
        if (volume != null) {
          level = (volume * 100).clamp(0, 100).toDouble();
          minLevel = 0;
          maxLevel = 100;
          levelStep = 1;
          levelUnit = '%';
        }
      case SmartHomeKind.climate:
        level = _asDouble(attributes['temperature']);
        minLevel = _asDouble(attributes['min_temp']);
        maxLevel = _asDouble(attributes['max_temp']);
        levelStep = _asDouble(attributes['target_temp_step']) ?? 1;
        final unit = attributes['temperature_unit'];
        levelUnit = unit is String ? unit : null;
      case _:
    }

    return SmartHomeTarget(
      id: entityId,
      name: name,
      kind: kind,
      isOn: isOn,
      isAvailable: isAvailable,
      level: level,
      minLevel: minLevel,
      maxLevel: maxLevel,
      levelStep: levelStep,
      levelUnit: levelUnit,
    );
  }

  /// Builds a target from one entry of Home Assistant's `GET /api/states`. <br>
  /// Throws [FormatException] when the entry is malformed OR entity domain is unsupported.
  factory SmartHomeTarget.fromHomeAssistantState(Map<String, dynamic> json) {
    final target = tryFromHomeAssistantState(json);
    if (target == null) {
      throw FormatException('unsupported entity domain');
    }
    return target;
  }
}

double? _asDouble(Object? value) => value is num ? value.toDouble() : null;
SmartHomeKind? kindForDomain(String domain) {
  return switch (domain) {
    "light" => SmartHomeKind.light,
    "switch" => SmartHomeKind.switchDevice,
    "fan" => SmartHomeKind.fan,
    "input_boolean" => SmartHomeKind.inputBoolean,
    "scene" => SmartHomeKind.scene,
    "script" => SmartHomeKind.script,
    "media_player" => SmartHomeKind.mediaPlayer,
    "climate" => SmartHomeKind.climate,
    "cover" => SmartHomeKind.cover,
    "lock" => SmartHomeKind.lock,
    _ => null
  };
}
