# 06.2 | Fatos e Bridge

Commit executado: b03d88f52786d33a7b7241cd4001bd84c8395911

**A:** fact_opportunity materializada com IDs originais, dimensões e valor anual único por ID. Não usar valor como receita realizada.

**B:** fatos de chamadas e atividade materializados em seus próprios grãos. Nenhum join direto entre fatos.

**C:** bridge registra associação e linhagem, sem copiar medida econômica. detail_rows é metadado de linhagem, não valor da oportunidade.

**D:** reversão das chaves para atributos de origem reconciliada; fatos e bridge mantêm população, medidas e linhagem.

**E:** drill-across sem fan-out; não aditividade reproduzida com as chaves dimensionais efetivamente materializadas.

**F:** 102/102 testes aprovados; 3 fatos e bridge persistidos; hashes repetidos; Silver, dimensões e XLSX intactos. Próximo: validação integrada do modelo, depois marts e fórmulas. Nenhuma recomendação comercial ou KPI final nesta etapa.
