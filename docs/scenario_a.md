# Cenario A — Demanda Ambigua de Negocio

> "Preciso de um dashboard para acompanhar a performance dos espacos parceiros. Consegue montar ate semana que vem?"

## Como eu responderia

Antes de abrir qualquer ferramenta, eu marcaria uma reuniao de 30 minutos com o Head de Operacoes para alinhar expectativas e escopo. Minha abordagem seria estruturar a demanda em tres eixos: o que medir, para quem e com que frequencia exatamente como disse na entrevista com o José.

## Perguntas que eu faria

1. **Qual problema voce esta tentando resolver?** Quero entender se o objetivo e identificar espacos com baixa performance para descredenciamento, negociar melhores condicoes com parceiros de alta performance, ou monitorar a operacao no dia a dia.

2. **Quem vai consumir esse dashboard?** Se e so o Head, posso fazer algo mais analitico. Se vai para o time de operacoes inteiro ou para parceiros, o nivel de detalhe e a linguagem mudam.

3. **O que voce considera "performance"?** Taxa de ocupacao? Receita gerada? Satisfacao do usuario (NPS)? Recorrencia de reservas? Taxa de no-show? Cada metrica conta uma historia diferente.

4. **Existe algum benchmark ou meta ja definida?** Por exemplo, taxa de no-show aceitavel abaixo de 10%, ou meta de ocupacao de 70%.

5. **Com que frequencia precisa ser atualizado?** Diario, semanal, mensal? Isso impacta a estrategia de materializacao e o custo de processamento.

6. **Ja existe algum relatorio ou planilha que voce usa hoje?** Isso me ajuda a entender o ponto de partida e o que ja funciona.

## Riscos que eu apontaria

- **Prazo de uma semana e agressivo** se os dados nao estiverem estruturados. Eu proporia um MVP em uma semana com as 3-4 metricas mais criticas, e iteracoes quinzenais para adicionar profundidade.
- **Dados de NPS ou satisfacao podem nao estar disponiveis** no data lake atual. Precisariamos mapear se essa informacao existe no Hubspot ou em outra fonte.
- **Sem definicao clara de "performance", cada stakeholder vai interpretar o dashboard de forma diferente.** Alinhamento previo evita retrabalho.
- **Prezo pela integridade nos prazos e pela transparência na comunicação. Acredito que fornecer feedbacks realistas, mesmo quando desafiadores, é fundamental para garantir a saúde do negócio e a sustentabilidade da equipe.**

## Datasets analiticos propostos

Eu criaria o modelo `mart_space_performance` (que ja esta implementado neste projeto) contendo:

- **Metricas de volume:** total de reservas, reservas completadas, usuarios e empresas unicos por espaco/mes
- **Metricas de qualidade:** taxa de no-show, taxa de cancelamento, taxa de conclusao, duracao media
- **Metricas financeiras:** receita total, receita por assento (proxy de eficiencia), creditos consumidos
- **Metricas de diversidade:** variedade de tipos de booking (indica versatilidade do espaco)

Para garantir dados atualizados e confiaveis:

- **Freshness:** configurado no `sources.yml` com alerta apos 24h sem atualizacao
- **Testes de qualidade:** unique, not_null, accepted_values e testes singulares rodando no CI a cada PR
- **Materializacao:** table com rebuild diario via Airflow, ou incremental se o volume justificar
- **Monitoramento:** alertas de falha de testes no Slack via integracao do Airflow com dbt test