import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/data/services/backup_service.dart';

void main() {
  test('BackupService defines schema version 1', () {
    expect(BackupService.currentSchemaVersion, 1);
  });
}
