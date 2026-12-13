import '../data/api_client.dart';
import 'payment.dart';

/// The longest carving the server accepts.
const maxCarvingLength = 40;

/// "Carve the Mountain": pays for a carving through Pi and lets the server
/// approve and complete it. The server checks everything again; this class
/// only drives the flow.
class CarveService {
  CarveService(this._api, this._pay);

  final ApiClient _api;
  final PayWithPi _pay;

  /// Asks the server whether [text] may be carved at [height] before the
  /// wallet opens; throws the server's [ApiException] when it may not.
  Future<void> check({required String text, required int height}) =>
      _api.post('/api/carvings/check', {'text': text.trim(), 'height': height});

  /// Reports someone else's carving. Throws [ApiException] on refusal.
  Future<void> report(String ref) => _api.post('/api/carvings/report', {'ref': ref});

  Future<PaymentOutcome> carve({required String text, required int height, required double price}) => _pay(
        PaymentRequest(
          amount: price,
          memo: 'Carve the Mountain at ${height}m',
          metadata: {'kind': 'carve', 'text': text.trim(), 'height': height},
        ),
        approve: (id) => _api.post('/api/payments/approve', {'paymentId': id}),
        complete: (id, txid) => _api.post('/api/payments/complete', {'paymentId': id, 'txid': txid}),
      );

  /// Settles a payment Pi reported as unfinished at sign-in: completes it if it
  /// reached the blockchain, cancels it if it never did. Never throws.
  Future<void> settle(PendingPayment? pending) async {
    if (pending == null) return;
    final txid = pending.txid;
    try {
      if (txid == null) {
        // Never signed in the wallet: cancel it, or Pi blocks every new payment.
        await _api.post('/api/payments/cancel', {'paymentId': pending.id});
      } else {
        await _api.post('/api/payments/complete', {'paymentId': pending.id, 'txid': txid});
      }
    } catch (_) {
      // the server will see it again at the next sign-in
    }
  }
}
