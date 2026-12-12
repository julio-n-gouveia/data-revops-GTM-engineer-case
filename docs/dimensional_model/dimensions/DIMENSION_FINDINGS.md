# 06.1 | Dimensões

Commit executado: 5ca17ca1a5355eda1b68debd6d161f296aede00f

**A:** dimensões de rótulos criadas com PK e unicidade; owner 0 reservado para ausência. O tamanho da dimensão Owner será medido, não presumido.

**B:** calendário contínuo cobre as datas usadas e os limites das janelas. Nenhum evento foi inventado; cobertura do trimestre continua não certificada.

**C:** 15 relacionamentos candidatos verificados sem multiplicar linhas e sem chaves não resolvidas na população elegível. NULL de data não aplicável e owner desconhecido são distintos de FK órfã.

**D:** 115/115 verificações aprovadas, 8 dimensões persistidas, 15 relacionamentos testados, zero FK não resolvida e hashes idênticos após reexecução. Silver e XLSX preservados. Gold parcial: somente dimensões. Próximo bloco: fact tables e bridge, sem KPI final.
