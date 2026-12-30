#!/usr/bin/env bash
# Stop : tant qu'une mission est « en cours » dans docs/missions/ du dépôt courant, Claude
# ne rend la main que si scripts/check.sh passe. Hors mission : no-op.
# Après MAX_TRIES échecs d'affilée, laisse Claude s'arrêter et prévient l'utilisateur.
set -uo pipefail
readonly MAX_TRIES=3
readonly LOG_LINES=80

input="$(cat)"
cwd="$(jq -r '.cwd // empty' <<<"$input" 2>/dev/null)" || exit 0
session="$(jq -r '.session_id // "inconnue"' <<<"$input" 2>/dev/null)" || exit 0
# Des agents écrivent encore : contrôle au tour suivant. Un serveur de dev (shell) ne le diffère pas.
[[ "$(jq -r '[.background_tasks[]? | select(.type == "subagent" or .type == "workflow" or .type == "teammate")] | length' <<<"$input" 2>/dev/null)" == 0 ]] || exit 0
[[ -d "$cwd" ]] || exit 0
root="$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null)" || exit 0
grep -qsE '^Statut : en cours[[:space:]]*$' "$root"/docs/missions/*.md || exit 0

state="${TMPDIR:-/tmp}/mission-gate-${session//[^A-Za-z0-9_-]/}"
if [[ -f "$root/scripts/check.sh" ]]; then
  if (cd "$root" && bash scripts/check.sh) >"$state.log" 2>&1 </dev/null; then
    rm -f "$state.log" "$state.tries"
    exit 0
  fi
else
  echo "scripts/check.sh absent : crée-le (tests, lint, typecheck, audit des dépendances)." >"$state.log"
fi

echo x >>"$state.tries"
if (($(wc -l <"$state.tries") > MAX_TRIES)); then
  rm -f "$state.tries"
  jq -nc --arg n "$MAX_TRIES" '{systemMessage: "Mission : scripts/check.sh échoue encore après \($n) relances."}'
  exit 0
fi
{
  echo "Mission en cours, scripts/check.sh ne passe pas :"
  tail -n "$LOG_LINES" "$state.log"
  echo "Corrige la cause sans affaiblir un test. Si tu es réellement bloqué, passe la mission en « Statut : bloquée » et dis pourquoi."
} >&2
echo "Contrôle en échec"
exit 2
