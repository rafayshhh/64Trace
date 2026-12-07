import 'chess_engine.dart';
import 'engine_factory_stub.dart'
    if (dart.library.ffi) 'engine_factory_native.dart'
    if (dart.library.js_interop) 'engine_factory_web.dart'
    as impl;

/// Creates the platform-appropriate local Stockfish [ChessEngine] instance.
ChessEngine createPlatformChessEngine() => impl.createEngine();
