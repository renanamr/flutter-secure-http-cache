class SweepReport {
  final int checked;
  final int expiredRemoved;
  final int corruptedRemoved;

  SweepReport({
    required this.checked,
    required this.expiredRemoved,
    required this.corruptedRemoved,
  });
}
