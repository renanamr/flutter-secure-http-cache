enum CachePolicyStrategy {
  /// Pega primeiramente com base no httpHeaders, caso não tenha usa a configuração base.
  /// E em ambos os casos pode ser sobrescrito pelos parâmetros locais do endpoint
  httpHeadersFirst,

  /// Usa somente os parâmetros que vem da requisição Http
  httpHeadersOnly,

  /// Usa a configuração base, e pode ser sobrescrito pelos parâmetros locais do endpoint
  configuration
}
