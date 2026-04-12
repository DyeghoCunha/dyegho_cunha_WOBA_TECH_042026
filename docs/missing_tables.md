# Tabelas e Informacoes que Solicitaria ao Time

## Tabelas que inferi e criei

Com base no schema parcial fornecido e no contexto de negocio da Woba muito similar a outro projeto que já trabalhei, inferi a existencia de 6 tabelas adicionais:

1. **booking_types**  Tipos de reserva (Hot Desk, Private Room, Meeting Room, Day Use, Dedicated Desk, Event Space). A coluna `booking_type_id` na tabela de bookings referencia essa entidade.

2. **booking_statuses**  Status possiveis de uma reserva (Pending, Confirmed, Completed, Cancelled, No Show, Expired). A coluna `status_id` precisa de uma tabela de referencia com descricao e flag de status terminal.

3. **users**  Colaboradores das empresas que fazem reservas. A coluna `user_id` indica que existe uma entidade separada de `companies`, representando o individuo.

4. **groups**  Grupos ou redes de escritorios. A coluna `group_id` sugere um agrupamento de espacos por regiao, rede ou parceiro.

5. **booking_reasons**  Motivos de reserva Focus Work, Team Meeting, Client Meeting, etc... Embora nao mencionado explicitamente, e pratica comum em plataformas de booking coletar o motivo.

6. **packages**  Pacotes adicionais de creditos vinculados a planos. Mencionado no enunciado como entidade relevante.

## Informacoes que eu buscaria

1. **Tabela de avaliacoes/NPS**  Existe feedback dos usuarios sobre os espacos? Se sim, qual a estrutura? Isso impactaria diretamente o dashboard de performance (Cenario A) e o modelo de recomendacao (Cenario B).

2. **Tabela de eventos Segment**  Quais eventos sao rastreados? Pageviews, buscas, cliques em espacos, filtros aplicados? Esses dados comportamentais seriam fundamentais para o agente de IA de recomendacao.

3. **Dados do Hubspot**  Quais campos do CRM estao disponiveis? Lifecycle stage, deal stage, health score? Isso enriqueceria a analise de churn e cross-sell.

4. **Regras de negocio de creditos**  Como funciona o rollover? Creditos nao usados expiram? Isso afeta o calculo da taxa de utilizacao.

5. **Hierarquia de planos**  Existe upgrade/downgrade? Historico de mudancas de plano por empresa? Isso e relevante para analise de expansao e contracao de receita.

6. **Dados de capacidade real**  O `available_seats` e atualizado em tempo real ou e estatico? Se dinamico, precisariamos de snapshots para calcular taxa de ocupacao real.

## Como conduziria essa conversa

Marcaria uma sessao de 1 hora com o Product Owner ou Tech Lead da aplicacao, levando o diagrama dimensional como base visual. Caminharia tabela por tabela, validando:
- Se a entidade existe no MySQL
- Se os campos que inferi estao corretos
- Se existem campos adicionais relevantes
- Se ha regras de negocio nao documentadas

Documentaria tudo no schema.yml como descricoes e compartilharia via dbt docs para validacao assincrona do time.

