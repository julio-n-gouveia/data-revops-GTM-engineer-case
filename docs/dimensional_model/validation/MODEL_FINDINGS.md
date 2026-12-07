# 06.3 | Validação integrada

Baseline: 440787db1fc5d132d6faebd968b8c9fcbdeeb81d

Commit executado: 0b67b162fd22a49692c64bd88aeb34c81345f7b3

**A:** 12 Parquet Gold e seis Silver verificados diretamente, com schema, hash e contagens. 217 testes históricos conferidos, não reexecutados. Apenas views em memória.

**B:** doze chaves primárias, domínios de rótulos, membro desconhecido e calendário validados nos arquivos publicados.

**C:** 16 relações auditadas, sem órfãos nem multiplicação de linhas. As duas datas opcionais possuem 124 nulos por papel, preservados.

**D:** fatos e bridge reconciliados bidirecionalmente com a Silver por conteúdo completo. Nenhuma transformação aplicada.

**E:** 191 conjuntos de categorias confrontados com Silver; 171 pares testados para invariância por ordem/repetição e limites de união. Aditividade de partições exclusivas e não aditividade de categorias confirmadas.

**F:** 693/693 novas verificações aprovadas; 12 tabelas auditadas, 16 FKs sem órfãos. Liberado com restrições para Data Marts. Silver, modelo e XLSX intactos. Não certifica CRM externo, não valida marts ou planilha final.
