# Quality Gate de saída

Baseline Silver: f060822fc72a6f8bfb0a2897eb9269bef2063152

Commit auditado: 9fc61330f90db714eb818b2228eb94a0408b33d7

**A:** seis Parquet publicados reconciliados com manifesto, schemas e hashes da repetição histórica; views em memória, sem reconstrução.

**B:** os 25 campos brutos das três fontes foram confrontados diretamente com o XLSX, em todas as linhas, sem alterar a Bronze.

**C:** regras de identidade, valor e status verificadas por ID. Conjuntos de atributos e linhagem preservados. A ambiguidade de cinco IDs e o formato anômalo continuam riscos semânticos tratados por política, não dados recuperados.

**D:** exceções preservadas e não atribuíveis; janelas reproduzidas; datas inválidas não interpretadas; lacunas de owners não imputadas. Uma data ruim não elimina o negócio de contagens válidas.

**E:** agregações independentes reconciliadas sem fan-out. A soma de segmentos de categoria excede o total por fato; este é um risco de consumo resolvido por contrato de medida, não por eliminar categorias.

**F:** 19 regras com evidência técnica e disposição residual. A matriz preserva 2 usos elegíveis, 15 condicionais e 4 bloqueados. Nenhuma validação de Gold/planilha final foi simulada.

**G — decisão:** APROVADO COM RESTRIÇÕES PARA MODELAGEM DIMENSIONAL. 172/172 verificações novas passaram, 19 regras com disposição e evidência, 80 testes históricos conferidos. Nenhuma mudança em Silver/XLSX; Bronze não foi reconstruída. Acurácia externa não certificada; Gold e fórmulas de entrega ainda não validadas.
