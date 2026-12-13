import 'package:sisyphus_core/sisyphus_core.dart';

import '../auth/identity.dart';
import '../events.dart';
import '../http/http_error.dart';
import '../payments/payment_desk.dart';
import 'carving.dart';
import 'carving_store.dart';

/// "Carve the Mountain": a player pays [price] π (a Pi user-to-app payment,
/// see [PaymentDesk]) to leave a short text at a height they have reached.
/// A [Subject]: every change to what is shown announces [CarvingsChanged].
/// Carvings never touch scores.
///
/// Kept civil by [carvingProblem] (no abuse, ads, contacts or mentions), at
/// most [CarvingRules.perDay] a day per player, and reports: enough of them
/// hide a carving, and an operator can hide or restore any.
class CarvingService with Subject<ServerEvent> implements Purchasable {
  CarvingService(this._store,
      {required this.price, required this.bestOf, this.onCarved, this.blocked = defaultBlockedWords, DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final CarvingStore _store;
  final double price;
  final Iterable<String> blocked;
  final DateTime Function() _now;

  /// The player's best height; a carving may not sit above it.
  final int Function(String uid) bestOf;

  /// Called with the carver's uid once words are carved.
  final void Function(String uid)? onCarved;

  /// What players see: every carving not hidden.
  List<Carving> get carvings => [for (final c in _store.all) if (!c.hidden) c];

  /// Everything, for an operator.
  List<Carving> get everything => _store.all;

  @override
  String get kind => 'carve';

  @override
  bool fulfilled(String paymentId) => _store.has(paymentId);

  @override
  Object order(Identity who, num amount, Map<String, dynamic> meta) {
    if (!samePrice(amount, price)) throw HttpError(400, 'wrong amount');
    return check(who, meta);
  }

  /// Whether [who] may carve `meta['text']` at `meta['height']`: asked
  /// before the wallet opens, and again when the payment is approved.
  ({int height, String text}) check(Identity who, Map<String, dynamic> meta) {
    final text = cleanCarvingText(meta['text']);
    if (text == null) throw HttpError(400, 'carvings are 1–$maxCarvingLength characters, without links');
    if (carvingProblem(text, blocked: blocked) case final problem?) throw HttpError(400, problem);
    final height = meta['height'];
    if (height is! int || height < 1 || height > bestOf(who.uid)) throw HttpError(400, 'you have not climbed that high');
    final dayAgo = _now().subtract(const Duration(days: 1)).millisecondsSinceEpoch;
    final today = _store.all.where((c) => c.uid == who.uid && c.at > dayAgo).length;
    if (today >= CarvingRules.perDay) throw HttpError(429, '${CarvingRules.perDay} carvings a day at most');
    return (height: height, text: text);
  }

  /// [who] reports the carving [ref]. Once [CarvingRules.reportsToHide]
  /// different players have, it is hidden. Guests cannot report, and no one
  /// can report their own.
  Future<void> report(Identity who, Object? ref) async {
    if (who.guest) throw HttpError(403, 'sign in with Pi to report');
    final c = ref is String ? _store.byRef(ref) : null;
    if (c == null) throw HttpError(404, 'no such carving');
    if (c.uid == who.uid) throw HttpError(400, 'that is your own carving');
    if (!c.reporters.add(who.uid)) return;
    final hide = !c.hidden && c.reporters.length >= CarvingRules.reportsToHide;
    if (hide) c.hidden = true;
    await _store.save();
    if (hide) notify(CarvingsChanged(carvings));
  }

  /// An operator hides or restores the carving [ref].
  Future<void> setHidden(Object? ref, {required bool hidden}) async {
    final c = ref is String ? _store.byRef(ref) : null;
    if (c == null) throw HttpError(404, 'no such carving');
    if (c.hidden == hidden) return;
    c.hidden = hidden;
    await _store.save();
    notify(CarvingsChanged(carvings));
  }

  @override
  Future<Map<String, dynamic>> fulfill(Identity who, String paymentId, Object order) async {
    final o = order as ({int height, String text});
    final carving = Carving(
      id: paymentId,
      uid: who.uid,
      username: who.username,
      height: o.height,
      text: o.text,
      at: _now().millisecondsSinceEpoch,
    );
    await _store.add(carving);
    onCarved?.call(who.uid);
    notify(CarvingsChanged(carvings));
    return {'carving': carving.toPublicJson()};
  }
}
