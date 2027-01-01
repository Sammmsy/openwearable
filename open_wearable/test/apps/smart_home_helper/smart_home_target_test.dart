import 'package:flutter_test/flutter_test.dart';
import 'package:open_wearable/apps/smart_home_helper/model/smart_home_target.dart';

void main() {
  test('Correctly maps the domains', () {
    expect(kindForDomain('light'), SmartHomeKind.light);
    expect(kindForDomain('switch'), SmartHomeKind.switchDevice);
    expect(kindForDomain('fan'), SmartHomeKind.fan);
    expect(kindForDomain('input_boolean'), SmartHomeKind.inputBoolean);
    expect(kindForDomain('scene'), SmartHomeKind.scene);
    expect(kindForDomain('script'), SmartHomeKind.script);
    expect(kindForDomain('media_player'), SmartHomeKind.mediaPlayer);
    expect(kindForDomain('climate'), SmartHomeKind.climate);
    expect(kindForDomain('cover'), SmartHomeKind.cover);
    expect(kindForDomain('lock'), SmartHomeKind.lock);
    expect(kindForDomain(''), isNull);
    expect(kindForDomain('computer'), isNull);
  });

  test('Correctly constructs a light target', () {
    final target = SmartHomeTarget.fromHomeAssistantState(<String, dynamic>{
      'entity_id': 'light.kitchen',
      'state': 'on',
      'attributes': {
        'friendly_name': 'Kitchen',
        'brightness': 128,
      },
    });

    expect(target.id, 'light.kitchen');
    expect(target.name, 'Kitchen');
    expect(target.kind, SmartHomeKind.light);
    expect(target.isAvailable, isTrue);
    expect(target.isOn, isTrue);
    expect(target.level, closeTo(50.2, 0.1));
    expect(target.minLevel, 0.0);
    expect(target.maxLevel, 100.0);
    expect(target.levelStep, 1.0);
    expect(target.levelUnit, '%');
  });

  test('Fallback to entity_id if no friendly_name present', () {
    final target = SmartHomeTarget.fromHomeAssistantState(<String, dynamic>{
      'entity_id': 'light.kitchen',
      'state': 'on',
    });

    expect(target.name, 'light.kitchen');
  });

  test('Default values for unavailable targets', () {
    final target = SmartHomeTarget.fromHomeAssistantState(<String, dynamic>{
      'entity_id': 'light.kitchen',
      'state': 'unavailable',
    });

    expect(target.isAvailable, isFalse);
    expect(target.isOn, isNull);
  });

  test('Media player with attributes', () {
    final target = SmartHomeTarget.fromHomeAssistantState(<String, dynamic>{
      'entity_id': 'media_player.bedroom',
      'state': 'paused',
      'attributes': {
        'volume_level': 0.4,
      },
    });

    expect(target.isOn, isTrue);
    expect(target.level, 40.0);
  });

  test('Climate entity with attributes', () {
    final target = SmartHomeTarget.fromHomeAssistantState(<String, dynamic>{
      'entity_id': 'climate.living_room',
      'state': 'auto',
      'attributes': {
        'temperature': 21.5,
        'min_temp': 16,
        'max_temp': 30,
        'temperature_unit': '°C',
      },
    });

    expect(target.isOn, isTrue);
    expect(target.level, 21.5);
    expect(target.minLevel, 16.0);
    expect(target.maxLevel, 30.0);
    expect(target.levelStep, 1.0);
    expect(target.levelUnit, '°C');
  });

  test("Scene's isOn is always null", () {
    final target = SmartHomeTarget.fromHomeAssistantState(<String, dynamic>{
      'entity_id': 'scene.bedroom',
      'state': '2026-12-31T20:00:00+00:00',
    });

    expect(target.isOn, isNull);
  });

  test('Malformed states throw FormatException', () {
    expect(
      () => SmartHomeTarget.fromHomeAssistantState({}),
      throwsA(isA<FormatException>()),
    );

    expect(
      () => SmartHomeTarget.fromHomeAssistantState(
        <String, dynamic>{'entity_id': 'light'},
      ),
      throwsA(isA<FormatException>()),
    );

    expect(
      () => SmartHomeTarget.fromHomeAssistantState(
        <String, dynamic>{'entity_id': 'light.kitchen'},
      ),
      throwsA(isA<FormatException>()),
    );

    expect(
      () => SmartHomeTarget.fromHomeAssistantState(
        <String, dynamic>{'entity_id': 'sensor.temp', 'state': 'on'},
      ),
      throwsA(isA<FormatException>()),
    );
  });
}
