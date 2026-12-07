import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/data/models/linked_account.dart';

void main() {
  group('LinkedAccount serialization', () {
    test('round-trips Chess.com account with ratings', () {
      final account = LinkedAccount(
        platform: ChessPlatform.chessCom,
        username: 'hikaru',
        connectedAt: DateTime.utc(2026, 1, 1),
        title: 'GM',
        ratings: const PlatformRatings(bullet: 3200, blitz: 3300, rapid: 2900),
      );

      final raw = account.toJsonString();
      final decoded = LinkedAccount.fromJsonString(raw);

      expect(decoded.platform, ChessPlatform.chessCom);
      expect(decoded.username, 'hikaru');
      expect(decoded.title, 'GM');
      expect(decoded.ratings.bullet, 3200);
      expect(decoded.ratings.blitz, 3300);
      expect(decoded.ratings.rapid, 2900);
      expect(decoded.ratings.classical, isNull);
    });
  });
}
