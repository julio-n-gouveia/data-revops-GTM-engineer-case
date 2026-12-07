# 07 | Data Marts

Commit executado: b7f948deae1a8b0e7b1c5d4d22f061a519974ccd

**A:** tracker conserva estados múltiplos e contagens por estado; detalhe por ID sustenta rastreabilidade. Chamadas agregadas separadamente por conta.

**B:** resumo de canais com total direto e sensibilidade à classificação ambígua; razão das somas, não média de taxas.

**C:** time e categoria materializados com chamadas por conjunto distinto de contas e total direto; somas de categorias são não aditivas.

**D:** cada segmento e total confrontado com agregações independentes da Silver, incluindo contagens, valores, chamadas, razões e sensibilidade.

**E:** o total usa razão das somas (equivalente a média ponderada pelos fechados classificados), não média simples das taxas.

**F:** 1481/1481 testes aprovados; cinco marts, CSVs de referência, SQL e manifesto publicados; idempotência verificada. Sem planilha final ou recomendação. Próximo: planilha formula-driven e Business Analytics.
