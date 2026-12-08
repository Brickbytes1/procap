import 'dart:typed_data';

import 'package:procap/features/bytes/bytes_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Bytes in memory, for tests. Opening a byte marks it opened; opening it again fails, as on the server.
class FakeBytesRepository implements BytesRepository {
  FakeBytesRepository({List<ByteSummary>? row}) : row = row ?? [];

  final List<ByteSummary> row;
  final List<({ByteShape shape, Uint8List photo})> dropped = [];

  @override
  Future<List<ByteSummary>> fetchRow() async => [...row];

  @override
  Future<OpenedByte> open(String byteId) async {
    final index = row.indexWhere((byte) => byte.id == byteId);
    if (index == -1 || row[index].opened) throw const ByteGoneException();
    final byte = row[index];
    row[index] = ByteSummary(
      id: byte.id,
      authorId: byte.authorId,
      authorName: byte.authorName,
      authorPhotoPath: byte.authorPhotoPath,
      shape: byte.shape,
      caption: byte.caption,
      createdAt: byte.createdAt,
      opened: true,
    );
    return const OpenedByte(photoUrl: 'https://example.test/byte.jpg');
  }

  /// When set, drops past this many fail like the server's daily limit.
  int? dailyLimit;

  @override
  Future<void> drop({required String userId, required Uint8List photo, required ByteShape shape, String? caption}) async {
    if (dailyLimit case final limit? when dropped.length >= limit) throw const PostgrestException(message: 'rate_limited');
    dropped.add((shape: shape, photo: photo));
  }

  /// The test person's earlier bytes, newest first, shown after those dropped in this test.
  final List<MyByte> history = [];

  /// The test person's bytes: those dropped in this test (live), then [history]; [before] pages by created time.
  @override
  Future<List<MyByte>> myBytes(String userId, {DateTime? before}) async {
    final all = [
      for (final (index, byte) in dropped.indexed.toList().reversed)
        MyByte(
          id: 'mine-$index',
          shape: byte.shape,
          createdAt: DateTime.now(),
          expiresAt: DateTime.now().add(const Duration(hours: 23, minutes: 30)),
          photoUrl: 'https://example.test/mine-$index.jpg',
        ),
      ...history,
    ];
    return [for (final byte in all) if (before == null || byte.createdAt.isBefore(before)) byte].take(myBytesPageSize).toList();
  }
}
