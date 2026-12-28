import 'package:flutter/widgets.dart';

/// The phone's own font size times the size chosen in Settings. Asks the phone
/// for each size, because Android makes large text grow less than small text.
class CombinedTextScaler extends TextScaler {
  final TextScaler phone;
  final double factor;
  const CombinedTextScaler(this.phone, this.factor);

  @override
  double scale(double fontSize) => phone.scale(fontSize) * factor;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => phone.textScaleFactor * factor;

  @override
  bool operator ==(Object other) =>
      other is CombinedTextScaler &&
      other.phone == phone &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(phone, factor);
}
