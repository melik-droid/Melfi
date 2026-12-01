import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether this is the phone app; notifications exist only there.
final phoneProvider = Provider<bool>((ref) => !kIsWeb);
