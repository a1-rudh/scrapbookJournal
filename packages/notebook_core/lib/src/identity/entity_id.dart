import 'dart:math';
import 'dart:typed_data';

/// Permanent identity of an independently addressable entity (ADR-0004).
///
/// Every persistent entity that can be referenced on its own, such as a
/// journal entry, document page, content block, attachment or tag, gets one
/// [EntityId] when it is created. It is a random version 4 UUID and it never
/// changes afterwards (PN-DAT-001).
///
/// Moving an entity, for example to another notebook or document, keeps its
/// id (PN-DAT-002, PN-DAT-027). Duplicating an entity gives the copy a new
/// id (PN-DAT-026).
final class EntityId implements Comparable<EntityId> {
  const EntityId._(this.value);

  /// Creates a new identity from the platform's secure random source.
  factory EntityId.generate() {
    final bytes = Uint8List(16);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = _random.nextInt(256);
    }
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // Version 4.
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 9562 variant.
    return EntityId._(_format(bytes));
  }

  /// Parses the text form of a version 4 UUID.
  ///
  /// Hex digits may be upper or lower case; [value] is always lower case.
  /// Throws a [FormatException] if [text] is not a version 4 UUID in the
  /// hyphenated 8-4-4-4-12 form.
  factory EntityId.parse(String text) {
    final id = tryParse(text);
    if (id == null) {
      // The rejected text is deliberately left out of the exception: it may
      // be user content, and exceptions can end up in logs (PN-SEC-020).
      throw const FormatException('Not a version 4 UUID.');
    }
    return id;
  }

  /// Like [EntityId.parse], but returns null instead of throwing.
  static EntityId? tryParse(String text) {
    final canonical = text.toLowerCase();
    return _pattern.hasMatch(canonical) ? EntityId._(canonical) : null;
  }

  /// Canonical text form, such as `1b4e28ba-2fa1-4d3b-a3f5-ef19b5a7633b`.
  final String value;

  static final Random _random = Random.secure();

  static final RegExp _pattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  static String _format(Uint8List bytes) {
    final buffer = StringBuffer();
    for (var i = 0; i < bytes.length; i++) {
      if (i == 4 || i == 6 || i == 8 || i == 10) {
        buffer.write('-');
      }
      buffer.write(bytes[i].toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  @override
  bool operator ==(Object other) => other is EntityId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  int compareTo(EntityId other) => value.compareTo(other.value);

  @override
  String toString() => value;
}
