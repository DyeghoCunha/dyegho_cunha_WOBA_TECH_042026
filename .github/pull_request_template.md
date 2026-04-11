## 📋 Descrição

<!-- Descreva as mudanças de forma clara. Referencie a issue: closes #XX -->

## 🏷️ Tipo de Mudança

- [ ] `feat:` Nova feature / modelo
- [ ] `fix:` Correção de bug
- [ ] `docs:` Documentação
- [ ] `test:` Testes
- [ ] `chore:` Manutenção / configuração
- [ ] `refactor:` Refatoração sem mudança de comportamento

## ✅ Checklist

### dbt
- [ ] `dbt compile` passa sem erros
- [ ] `dbt test` passa sem falhas
- [ ] Modelos documentados no `schema.yml`
- [ ] Materialização adequada configurada
- [ ] Sem `SELECT *` em nenhum modelo

### Qualidade
- [ ] SQL revisado (sem duplicatas, joins corretos)
- [ ] Testes genéricos adicionados (unique, not_null)
- [ ] Teste singular adicionado (se aplicável)

### Documentação
- [ ] README atualizado (se necessário)
- [ ] Screenshots incluídos (se mudança visual)

## 📸 Screenshots / Evidências

<!-- Cole prints do dbt docs, lineage graph, ou resultados de query -->
