# Data Quality 03.6 | Completude condicional

Commit executado: be8e8084fb8d07a4acaec6ed6dd193d09e4c21e4

**A — completude condicional:** Loss Reason: Lost: 0/192 linhas; Loss Reason: non-Lost should be blank: 0/61 linhas; Contract dates: Won: 0/43 linhas; Evaluation end: Evaluation (alert): 0/18 linhas; Consolidated Owner: all: 0/253 linhas. Preenchimento não certifica validade do valor; datas inválidas já identificadas em 03.4.

**B — owners:** Consolidated Owner: 0 linhas ausentes, 0 IDs sem nenhum valor disponível, 0 IDs com um valor disponível em outra linha; Partnerships Owner: 21 linhas ausentes, 17 IDs sem nenhum valor disponível, 0 IDs com um valor disponível em outra linha; Data Strategy Owner: 15 linhas ausentes, 4 IDs sem nenhum valor disponível, 0 IDs com um valor disponível em outra linha. Não substituir automaticamente funções distintas. Atribuição por Consolidated Owner pode ter cobertura diferente de atribuição por função.

**C — domínio:** Opportunity Stage: 0 linhas fora dos valores candidatos; Partner Status: 0 linhas fora dos valores candidatos; Opportunity Type: 0 linhas fora dos valores candidatos. 0 valores anuais ausentes/não numéricos/não finitos/negativos; 0 zeros. Os domínios observados não substituem cadastro mestre.

**D — identidade residual:** comprimento modal 18; 1 IDs com comprimento distinto; 1 pares candidatos por remoção de um caractere. Conferir atributos e categorias. A chave anômala não será alterada nesta investigação; o enunciado não impõe padrão externo de ID.

**Disposição candidata:** aplicar obrigatoriedade por estágio/uso, preservar owners por função, nunca imputar owner de outra função. Manter valores monetários no grão de oportunidade sob premissa validada. Investigar identidade anômala no gate; validar todos os tratamentos, riscos residuais e elegibilidade por KPI antes de Silver.

Fonte e Bronze preservadas. Nenhuma correção aplicada. Próxima etapa: Quality Gate.
