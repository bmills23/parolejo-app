/// The second to resume a lesson at after leaving it at [position]: 0 near
/// the end, so a finished lesson starts from the beginning.
int resumeSeconds(Duration position, Duration duration) {
  final atEnd =
      duration > Duration.zero &&
      position >= duration - const Duration(seconds: 2);
  return atEnd ? 0 : position.inSeconds;
}
