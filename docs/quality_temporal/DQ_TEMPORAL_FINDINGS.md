# Data Quality 03.4 | Qualidade temporal

Commit executado: 26b7d6d48bc665c5870fa7b934b2fa00bc4e6285

**A — validade:** Term Start: 251 válidas, 0 ausentes, 2 não convertíveis; Term End: 76 válidas, 177 ausentes, 0 não convertíveis; Evaluation End Date: 214 válidas, 38 ausentes, 1 não convertíveis. Não imputar valores; conferir a lista de datas inválidas e sua linhagem.

**B — ordem:** 74 pares de datas válidos; 3 terminam antes do início; 0 terminam no mesmo dia. 18 avaliações terminam após o início contratual e 0 após o fim: alertas, não prova de erro. Não calcular duração de pares inválidos.

**C — estágio:** 43 linhas Won; 4 não permitem duração contratual com ordem válida, abrangendo 4 IDs. 210 linhas não Won possuem algum campo contratual preenchido. A classificação de estágio deve ser preservada; investigar finalidade das datas.

**D — variação:** a tabela distingue datas divergentes por ID geral e no subconjunto Won. Datas futuras/passadas em relação ao corte são alertas e não determinam vigência efetiva ou estágio histórico.

**E — duração:** 39 linhas Won elegíveis para duração diagnóstica; mediana 211 dias, média 219.2 dias. Não interpretar como ciclo de venda ou duração por negócio único. A dispersão pode refletir contratos distintos ou replicação por categoria.

**F — união de falhas demonstráveis:** 6 linhas e 5 IDs com data não convertível ou ordem contratual invertida. As regras se sobrepõem. Ausências, datas futuras e avaliações após início são tratadas separadamente. Próximo: qualidade dos canais, completude condicional e Quality Gate. Nenhum tratamento executado.

Bronze e XLSX preservados. Nenhuma correção aplicada.
