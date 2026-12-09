/// Who pushes the stone, and in what. Shared by the client (to draw them)
/// and the server (to sell and check them). Looks are cosmetic only: they
/// never touch the climb, the score or the ranking.
library;

/// A playable figure. Both are free.
class Character {
  const Character(this.id, this.name, this.pronoun);

  final String id;
  final String name;
  final String pronoun;
}

/// Colors of a skin, as 0xAARRGGBB.
class SkinColors {
  const SkinColors({
    required this.skin,
    required this.hair,
    required this.cloth,
    required this.trim,
    this.glow,
  });

  final int skin, hair, cloth, trim;

  /// A soft halo around the figure, if any.
  final int? glow;
}

/// An outfit for one character. Free when [price] is 0, otherwise sold for
/// [price] π.
class Skin {
  const Skin(this.id, this.characterId, this.name, this.blurb, this.price, this.colors,
      {this.unlockedBy, this.art, this.tint});

  final String id;
  final String characterId;
  final String name;
  final String blurb;
  final double price;
  final SkinColors colors;

  /// The feat that unlocks this skin; it cannot be bought.
  final String? unlockedBy;

  /// Whose picture this skin is drawn with (its own when null), and a color
  /// washed over it (0xAARRGGBB), for skins that recolor another's art.
  final String? art;
  final int? tint;

  String get artId => art ?? id;

  /// Everyone has it from the start.
  bool get free => price == 0 && unlockedBy == null;
}

/// Seorin, the Herald (silver hair), and Sea, the Analyst (red hair): the
/// two who push the stone in the story. Ids are kept from earlier versions.
const characters = [
  Character('her', 'Seorin', 'She'),
  Character('sea', 'Sea', 'She'),
];

const skins = [
  Skin('her-exile', 'her', 'Exile', 'The robe she was condemned in.', 0,
      SkinColors(skin: 0xFFF6DCC8, hair: 0xFFE4E6EF, cloth: 0xFFF1EEF8, trim: 0xFFA58AD0)),
  Skin('her-starlight', 'her', 'Starlight', 'Dressed for a summit that is not there.', 1,
      SkinColors(skin: 0xFFF6DCC8, hair: 0xFFEEF0F6, cloth: 0xFFF7F4FB, trim: 0xFF8E6CD6, glow: 0x33C9B8FF)),
  Skin('her-lilac', 'her', 'Lilac', 'A short reprieve. It never lasts.', 1,
      SkinColors(skin: 0xFFF6DCC8, hair: 0xFFE8E9F2, cloth: 0xFFECE6F8, trim: 0xFFB28CE8)),
  Skin('her-herald', 'her', 'Herald', 'Sent by the gods to watch the stone fall.', 1,
      SkinColors(skin: 0xFFF6DCC8, hair: 0xFFEEF0F6, cloth: 0xFFF5F4F8, trim: 0xFF2E3270)),
  Skin('her-envoy', 'her', 'Envoy', 'She carries the verdict. It has not changed.', 1,
      SkinColors(skin: 0xFFF6DCC8, hair: 0xFFEEF0F6, cloth: 0xFFF4F2EE, trim: 0xFFC9A55A)),
  Skin('sea-analyst', 'sea', 'Analyst', 'She wants to know why. She pushes anyway.', 0,
      SkinColors(skin: 0xFFF6DCC8, hair: 0xFFB3311F, cloth: 0xFFF4F2EE, trim: 0xFF26306B)),
  // Earned, not bought: Sea's coat in other lights.
  Skin('sea-dust', 'sea', 'Dust', 'A thousand meters ground into the coat.', 0,
      SkinColors(skin: 0xFFE9D2B8, hair: 0xFF8E5A3A, cloth: 0xFFD9CBB2, trim: 0xFF6B5A48),
      unlockedBy: 'total-1000', art: 'sea-analyst', tint: 0x66A2805A),
  Skin('sea-night', 'sea', 'Night', 'Seven dawns, the same stone.', 0,
      SkinColors(skin: 0xFFB9C3D9, hair: 0xFF5A2A4A, cloth: 0xFF2B3354, trim: 0xFF9DB4FF, glow: 0x447A8CFF),
      unlockedBy: 'streak-7', art: 'sea-analyst', tint: 0x7024307A),
  Skin('sea-laurel', 'sea', 'Laurel', 'Crowned for a week. The stone did not notice.', 0,
      SkinColors(skin: 0xFFF6DCC8, hair: 0xFFB3311F, cloth: 0xFFF4EBD6, trim: 0xFFD4AF37, glow: 0x33FFE08A),
      unlockedBy: 'podium', art: 'sea-analyst', tint: 0x55D4AF37),
];

const defaultCharacterId = 'her';

Character? characterById(String id) {
  for (final c in characters) {
    if (c.id == id) return c;
  }
  return null;
}

Skin? skinById(String id) {
  for (final s in skins) {
    if (s.id == id) return s;
  }
  return null;
}

Iterable<Skin> skinsOf(String characterId) => skins.where((s) => s.characterId == characterId);

/// The free skin every character starts with.
Skin defaultSkinOf(String characterId) => skinsOf(characterId).firstWhere((s) => s.free);

/// What a player wears: a character and one of its skins.
class Look {
  const Look(this.characterId, this.skinId);

  static final standard = Look(defaultCharacterId, defaultSkinOf(defaultCharacterId).id);

  final String characterId;
  final String skinId;

  Skin get skin => skinById(skinId) ?? defaultSkinOf(characterId);

  Map<String, dynamic> toJson() => {'character': characterId, 'skin': skinId};

  /// A valid look from JSON, or [standard] when it names nothing known.
  static Look fromJson(Object? j) {
    if (j is Map) {
      final c = j['character'], s = j['skin'];
      final skin = s is String ? skinById(s) : null;
      if (c is String && skin != null && skin.characterId == c) return Look(c, skin.id);
    }
    return standard;
  }
}
