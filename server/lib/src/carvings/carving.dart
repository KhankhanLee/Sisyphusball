/// Words a player paid to leave on the mountain at a height they reached.
///
/// Players can report a carving; once [CarvingRules.reportsToHide] different
/// players have, it is hidden, and an operator can hide or restore it.
class Carving {
  Carving({
    required this.id,
    required this.username,
    required this.height,
    required this.text,
    required this.at,
    this.uid,
    Set<String>? reporters,
    this.hidden = false,
  }) : reporters = reporters ?? {};

  factory Carving.fromJson(Map<String, dynamic> j) => Carving(
        id: j['id'] as String,
        username: j['username'] as String,
        height: j['height'] as int,
        text: j['text'] as String,
        at: j['at'] as int? ?? 0,
        uid: j['uid'] as String?,
        reporters: {for (final r in j['reporters'] as List? ?? const []) r as String},
        hidden: j['hidden'] as bool? ?? false,
      );

  /// The Pi payment identifier that paid for it.
  final String id;
  final String username;
  final int height;
  final String text;
  final int at; // ms since epoch

  /// Who carved it (older carvings did not keep it).
  final String? uid;

  /// Players who reported it, by uid.
  final Set<String> reporters;

  /// Hidden carvings are kept, but never shown.
  bool hidden;

  /// A public handle for reporting it, so the payment id stays private.
  String get ref => _fnv64(id);

  /// What clients see (the payment id and reports stay on the server).
  Map<String, dynamic> toPublicJson() => {'ref': ref, 'username': username, 'height': height, 'text': text, 'at': at};

  /// What an operator sees.
  Map<String, dynamic> toAdminJson() => {...toPublicJson(), 'reports': reporters.length, 'hidden': hidden};

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'height': height,
        'text': text,
        'at': at,
        if (uid != null) 'uid': uid,
        if (reporters.isNotEmpty) 'reporters': reporters.toList(),
        if (hidden) 'hidden': true,
      };
}

/// FNV-1a, 64 bits, as hex: a short stable handle that does not reveal [s].
String _fnv64(String s) {
  var h = 0xcbf29ce484222325;
  for (final c in s.codeUnits) {
    h ^= c;
    h *= 0x100000001b3;
  }
  return h.toUnsigned(64).toRadixString(16).padLeft(16, '0');
}

const maxCarvingLength = 40;

/// How carvings are kept civil.
abstract final class CarvingRules {
  /// Carvings one player may make in a day.
  static const perDay = 3;

  /// Different players' reports that hide a carving.
  static const reportsToHide = 3;
}

final _linkLike = RegExp(r'(https?:|www\.|\w\.(com|net|org|io|app|me|xyz|link|ly|gg|co|kr)\b)', caseSensitive: false);
final _control = RegExp(r'[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2066-\u2069]');

/// Seven digits or more, however they are spaced: a phone number or an id.
final _longNumber = RegExp(r'\d(?:[\s\-.]*\d){6,}');

/// Words never carved: slurs and abuse, and the vocabulary of ads and
/// gambling, in English and Korean. Matched inside the text with spaces and
/// punctuation removed, so "s h i t" is caught too. More can be added with
/// the CARVING_BLOCKLIST setting.
const defaultBlockedWords = [
  // abuse
  'fuck', 'shit', 'bitch', 'cunt', 'nigger', 'nigga', 'faggot', 'retard', 'whore', 'slut',
  '시발', '씨발', '씨빨', 'ㅅㅂ', 'ㅆㅂ', '병신', 'ㅂㅅ', '좆', '존나', '개새끼', '개새기', '니애미', '느금',
  // ads, gambling, contact
  'casino', 'gambling', 'betting', 'telegram', 'whatsapp', 'kakaotalk', 'openkakao', 'airdrop', 'referral',
  '카지노', '도박', '토토', '바카라', '슬롯', '텔레그램', '카톡', '오픈채팅', '에어드랍', '추천인', '수익보장',
];

String _squash(String s) => s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

/// Why [text] cannot be carved, or null when it can.
String? carvingProblem(String text, {Iterable<String> blocked = defaultBlockedWords}) {
  if (text.contains('@')) return 'no @mentions';
  if (_longNumber.hasMatch(text)) return 'no phone numbers or long numbers';
  final flat = _squash(text);
  for (final word in blocked) {
    final w = _squash(word);
    if (w.isNotEmpty && flat.contains(w)) return 'that cannot be carved here';
  }
  return null;
}

/// The text as it will be carved, or null when it cannot be: empty, longer
/// than [maxCarvingLength], or carrying a link or control characters.
String? cleanCarvingText(Object? raw) {
  if (raw is! String) return null;
  if (_control.hasMatch(raw.replaceAll(RegExp(r'[\t\n\r]'), ' '))) return null;
  final text = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (text.isEmpty || text.runes.length > maxCarvingLength) return null;
  if (_linkLike.hasMatch(text)) return null;
  return text;
}
