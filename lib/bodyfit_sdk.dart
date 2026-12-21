/// Find Bodyfit scales, measure body composition over Bluetooth, and recalculate stored results.
///
/// Start with [Bodyfit]. Before you scan, set up Bluetooth permissions; see "Request Bluetooth
/// permissions" in the README.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// One library made of parts, so that the codec can call the private constructors of the public types.
part 'src/bodyfit.dart';
part 'src/body_result.dart';
part 'src/channel.dart';
part 'src/codec.dart';
part 'src/measurement_types.dart';
part 'src/sealed_record.dart';
