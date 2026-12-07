# Data Quality 03.5 | Channel Activity

Commit executado: 197e0565f210d29a5c783119d26dfec8ef190dfa

**A — chave e cobertura:** 35 linhas; 35 chaves distintas, 0 repetidas, 0 vazias; 0 trimestres fora do formato. Grade observada: 7 canais × 5 trimestres, 0 combinações ausentes. Presença de registros não certifica cobertura integral de cada trimestre.

**B — domínio:** 0 linhas com falha de domínio; 0 com reunião e outreach zero; 0 com reuniões acima do outreach (inclui casos de outreach zero); 0 com outreach positivo sem reuniões. Zero não é nulo. Não corrigir alertas de volume sem validar a semântica e o lag.

**C — extremos:** 7 candidatos ao IQR global; distribuição por canal: Cold Outbound: 5; Conference: 2. Investigar mecanismos de volume antes de classificar como erro. Preservar os valores observados.

**Leitura:** cada ponto representa um trimestre, e o traço indica a mediana do canal. Separar mecanismos de aquisição ajuda a interpretar extremos globais; cinco observações por canal não permitem inferência robusta de distribuição.

**D — relacionamento:** 0 canais só em Activity, 0 só em Opportunity; 0 IDs com canais divergentes. JOIN direto por canal produz 1265 linhas. Agregar cada fato independentemente antes de relacionar a dimensão. Comparação entre períodos/coortes não validada.

**E — comparabilidade:** 5 trimestres observados (2025 Q4, 2026 Q1, 2026 Q2, 2026 Q3, 2026 Q4). 7/7 canais possuem denominador positivo agregado. Confirmar corte e cobertura de 2026 Q4, atribuição temporal de oportunidades e comparabilidade dos touches. Sem custo, não estimar ROI/CAC. Sem data de aquisição/fechamento, não certificar conversão de coorte.

**Disposição candidata:** preservar grão canal-trimestre, valores válidos e alertas de outliers; não somar atividade após join com oportunidades; usar indicadores apenas com janelas e denominadores documentados. Custos e coortes não disponíveis. Próximo bloco: completude condicional das oportunidades; Quality Gate ainda pendente.

Fonte e Bronze preservadas. Nenhuma correção aplicada.
