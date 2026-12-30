#!/usr/bin/env bash
# Stop : tant que la mission de cette session est « en cours » dans docs/missions/, Claude
# ne rend la main que si scripts/check.sh passe. Hors mission : no-op.
# Session ouverte au-dessus des dépôts (/workspace) : cherche sa mission dans chacun d'eux.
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

# has_mission <dépôt> <session supposée si la mission n'en déclare pas>
has_mission() {
  local file owner
  for file in "$1"/docs/missions/*.md; do
    grep -qsE '^Statut : en cours[[:space:]]*$' "$file" || continue
    owner="$(sed -nE 's/^Session : ([^[:space:]]+)[[:space:]]*$/\1/p' "$file" | head -n 1)"
    [[ "${owner:-$2}" == "$session" ]] && return 0
  done
  return 1
}

if root="$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null)"; then
  has_mission "$root" "$session" || exit 0
else
  root=""
  for dir in "$cwd"/*/; do
    if has_mission "${dir%/}" ""; then root="${dir%/}"; break; fi
  done
  [[ -n "$root" ]] || exit 0
fi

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
  echo "Mission en cours dans $root, scripts/check.sh ne passe pas :"
  tail -n "$LOG_LINES" "$state.log"
  echo "Corrige la cause sans affaiblir un test. Si tu es réellement bloqué, passe la mission en « Statut : bloquée » et dis pourquoi."
} >&2
exit 2
