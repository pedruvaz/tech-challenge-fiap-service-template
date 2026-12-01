#!/usr/bin/env bash
# Troca `service-template` pelo nome do novo serviço em todo o repo
# (exceto .git, node_modules, dist e coverage). Funciona em macOS e Linux.
# Não toca em `tech-challenge-fiap-service-template` (o repo do template, que o
# CI do serviço referencia) e passa o CI a usar o workflow compartilhado.
# Uso: scripts/rename-service.sh billing-service
set -euo pipefail

NOVO="${1:-}"
if [[ ! "$NOVO" =~ ^[a-z][a-z0-9-]*$ ]]; then
  echo "Uso: $0 <nome-do-servico>  (minúsculas, números e hífen)" >&2
  exit 1
fi

cd "$(dirname "$0")/.."

grep -rIl --exclude-dir=.git --exclude-dir=node_modules --exclude-dir=dist \
  --exclude-dir=coverage --exclude=package-lock.json --exclude=rename-service.sh 'service-template' . \
  | while IFS= read -r arquivo; do
      NOVO="$NOVO" perl -pi -e 's/(?<!fiap-)service-template/$ENV{NOVO}/g' "$arquivo"
    done

# O serviço passa a usar o workflow compartilhado do template: troca o `uses`
# local, tira o `deploy: false` (só o template não é implantado) e apaga a
# cópia local. Vem depois da troca geral, que preserva a URL do template.
CI=.github/workflows/ci.yml
if [[ -f "$CI" ]]; then
  perl -pi -e 's{uses: \./\.github/workflows/service-ci\.yml}{uses: pedruvaz/tech-challenge-fiap-service-template/.github/workflows/service-ci.yml\@main}; $_ = "" if /^\s*#.*não é implantado/ || /^\s*deploy: false\s*$/' "$CI"
  perl -0pi -e 's/\A# O template chama.*?\n(?=name:)/# Chama o workflow reutilizável do repositório do template (KAN-87).\n# Os checks são `CI \/ Lint`, `CI \/ Build`, `CI \/ Testes`,\n# `CI \/ Build da imagem Docker` e `CI \/ SonarCloud`.\n/s' "$CI"
  rm -f .github/workflows/service-ci.yml
fi

# O package-lock tem o nome só nas duas primeiras entradas; troca só ali.
if [[ -f package-lock.json ]]; then
  NOVO="$NOVO" perl -pi -e 's/"name": "service-template"/"name": "$ENV{NOVO}"/ if $. <= 12' package-lock.json
fi

# O nome novo muda o tamanho das linhas, e o prettier (checado no Lint da CI)
# passa a querer quebrá-las ou juntá-las de outro jeito.
if [[ -x node_modules/.bin/prettier ]]; then
  npm run --silent format
else
  echo "Rode 'npm install && npm run format' antes de commitar." >&2
fi

echo "Renomeado para '$NOVO'."
