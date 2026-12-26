/* Copyright (C) Brett Sutton - All Rights Reserved
 * Released under the MIT license.
 * Written by Brett Sutton <bsutton@onepub.dev>, Jan 2022
 */

// Dart compiled to JavaScript represents int and double with the same
// number type. Dart VM and dart2wasm distinguish them and have 64-bit ints.
// Avoid legacy dart.library.html (which triggers WASM incompatibility in
// pub.dev analysis) and 64-bit integer literals (which dart2js rejects).
const bool _isJavaScript = identical(1, 1.0);

/// Common constants for all platforms.
const int maxInt = _isJavaScript ? 9007199254740992 : -1 >>> 1;

/// Common constants for all platforms.
// The historical native constant was 0xffffffffffffffff (signed -1).
// Preserve that public value here; changing it is outside the WASM fix.
const minInt = _isJavaScript ? -9007199254740992 : -1;
