class PinConfig {
  final String hostname;
  final List<String> pins;
  final bool enforceOnSubdomains;

  PinConfig({
    required this.hostname,
    required this.pins,
    required this.enforceOnSubdomains,
  });
}
