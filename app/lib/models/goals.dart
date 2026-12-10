import '../data/models.dart';

/// Early feats, in the order a new player meets them. The first one not
/// yet earned is the player's next goal; once all are earned there is none.
const goalFeats = ['wall', 'hundred', 'two-hundred'];

/// The id of the next feat to aim for, or null.
String? nextGoalFeat(Standing s) => goalFeats.where((f) => !s.feats.contains(f)).firstOrNull;
