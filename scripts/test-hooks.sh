#!/usr/bin/env bash
# test-hooks.sh — rejoue des entrées JSON d'exemple sur chaque hook et vérifie leur comportement.
# Les phrases de clôture viennent de mon historique réel.
# Code de sortie : 0 si tout passe, 1 sinon.
set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOKS="$REPO/hooks"
failures=0
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

pass() { printf '  ✓ %s\n' "$1"; }
fail() {
  printf '  ✗ %s\n' "$1"
  failures=$((failures + 1))
}

# expect_silent <description> <hook> <entrée>
expect_silent() {
  local out code
  out="$(printf '%s' "$3" | "$HOOKS/$2" 2>&1)"
  code=$?
  if [[ $code -eq 0 && -z "$out" ]]; then pass "$1"; else fail "$1 (code $code, sortie : ${out:0:120})"; fi
}

# expect_json <description> <hook> <entrée> <filtre jq qui doit valoir true>
expect_json() {
  local out code
  out="$(printf '%s' "$3" | "$HOOKS/$2" 2>/dev/null)"
  code=$?
  if [[ $code -eq 0 ]] && jq -e "$4" <<<"$out" >/dev/null 2>&1; then pass "$1"; else fail "$1 (code $code, sortie : ${out:0:120})"; fi
}

prompt_input() { jq -nc --arg p "$1" '{hook_event_name: "UserPromptSubmit", prompt: $p}'; }
file_input() { jq -nc --arg f "$1" '{hook_event_name: "PostToolUse", tool_name: "Edit", tool_input: {file_path: $f}}'; }

echo "→ session-close.sh"
for phrase in "on va arreter la pour aujourd'hui" "Ok j'ai push, à demain" "Ok merci claude. A demain !" \
  "merci bonne nuit" "J'ai tout pousser. Merci on s'arrête là pour aujourd’hui" \
  "commit sans mention de claude code ni de la session on reprend demain"; do
  expect_json "clôture : « $phrase »" session-close.sh "$(prompt_input "$phrase")" \
    '.hookSpecificOutput.hookEventName == "UserPromptSubmit" and (.hookSpecificOutput.additionalContext | length > 0)'
done
for phrase in "Ok j'ai push on enchaine." "arrête là, ce n'est pas ce que je veux" \
  "prévois le déploiement de demain matin" "voilà demain on verra"; do
  expect_silent "pas une clôture : « $phrase »" session-close.sh "$(prompt_input "$phrase")"
done
expect_silent "entrée illisible" session-close.sh "pas du json"

echo "→ format-python.sh"
mkdir -p "$tmp/plain"
printf 'x=1\n' >"$tmp/plain/a.py"
expect_silent "fichier non Python ignoré" format-python.sh "$(file_input "$tmp/plain/a.ts")"
expect_silent "fichier absent ignoré" format-python.sh "$(file_input "$tmp/plain/absent.py")"
expect_silent "Python sans ruff configuré : no-op" format-python.sh "$(file_input "$tmp/plain/a.py")"
if [[ "$(cat "$tmp/plain/a.py")" == "x=1" ]]; then pass "fichier intact sans ruff configuré"; else fail "fichier modifié sans ruff configuré"; fi

project="$tmp/ruff-project"
mkdir -p "$project"
printf '[project]\nname = "t"\nversion = "0"\nrequires-python = ">=3.10"\n\n[tool.ruff]\nline-length = 100\n' >"$project/pyproject.toml"
printf 'import sys\nimport os\nx=1\n' >"$project/b.py"
if (cd "$project" && uv venv -q && uv pip install -q --offline ruff) >/dev/null 2>&1; then
  expect_silent "ruff configuré : hook silencieux" format-python.sh "$(file_input "$project/b.py")"
  result="$(cat "$project/b.py")"
  if grep -qx 'x = 1' <<<"$result"; then pass "ruff format appliqué"; else fail "ruff format non appliqué : ${result//$'\n'/|}"; fi
  if [[ "$(grep -n '^import' <<<"$result" | tr '\n' ' ')" == "1:import os 2:import sys " ]]; then
    pass "imports triés et conservés même inutilisés"
  else
    fail "imports inattendus : ${result//$'\n'/|}"
  fi
else
  echo "  - ruff indisponible hors ligne : cas positif non testé"
fi

echo "→ notify.sh"
expect_json "séquence OSC 9 produite" notify.sh \
  '{"hook_event_name":"Notification","notification_type":"permission_prompt","message":"Claude needs your permission"}' \
  '.terminalSequence | startswith("]9;") and endswith("") and contains("permission")'
expect_json "message absent : texte par défaut" notify.sh '{"hook_event_name":"Notification"}' \
  '.terminalSequence | contains("Claude attend")'
expect_json "caractères de contrôle retirés du message" notify.sh "$(jq -nc '{message: "abc\nd"}')" \
  '.terminalSequence | ltrimstr("]9;") | rtrimstr("") | test("[\n]") | not'

echo "→ mission-gate.sh"
export TMPDIR="$tmp"
repo="$tmp/mission"
mkdir -p "$repo/docs/missions" "$repo/scripts" "$repo/sous-dossier"
git -C "$repo" init -q
gate_input() { jq -nc --arg c "$repo/sous-dossier" --arg s "$1" '{hook_event_name: "Stop", session_id: $s, cwd: $c}'; }
expect_block() {
  local err code
  err="$(gate_input "$2" | "$HOOKS/mission-gate.sh" 2>&1 >/dev/null)"
  code=$?
  if [[ $code -eq 2 && "$err" == *"$3"* ]]; then pass "$1"; else fail "$1 (code $code, stderr : ${err:0:120})"; fi
}
printf 'echo "test rouge"; exit 1\n' >"$repo/scripts/check.sh"
expect_silent "sans mission : no-op" mission-gate.sh "$(gate_input a)"
printf 'Statut : à valider\n' >"$repo/docs/missions/m.md"
expect_silent "mission à valider : no-op" mission-gate.sh "$(gate_input a)"
printf 'Statut : en cours\n' >"$repo/docs/missions/m.md"
for try in 1 2 3; do expect_block "contrôle rouge : relance $try" a "test rouge"; done
expect_json "quatrième échec : arrêt signalé" mission-gate.sh "$(gate_input a)" '.systemMessage | contains("3 relances")'
expect_silent "sous-agent en cours : contrôle différé" mission-gate.sh \
  "$(gate_input b | jq -c '.background_tasks = [{id: "1", type: "subagent"}]')"
gate_input_dev() { gate_input "$1" | jq -c '.background_tasks = [{id: "1", type: "shell"}]'; }
if gate_input_dev d | "$HOOKS/mission-gate.sh" >/dev/null 2>&1; then
  fail "serveur de dev en fond : contrôle maintenu"
else
  pass "serveur de dev en fond : contrôle maintenu"
fi
printf 'exit 0\n' >"$repo/scripts/check.sh"
expect_silent "contrôle vert : arrêt permis" mission-gate.sh "$(gate_input a)"
rm "$repo/scripts/check.sh"
expect_block "check.sh absent : demandé" c "check.sh absent"
printf 'Statut : bloquée\n' >"$repo/docs/missions/m.md"
expect_silent "mission bloquée : arrêt permis" mission-gate.sh "$(gate_input c)"
expect_silent "entrée illisible" mission-gate.sh "pas du json"
printf 'exit 1\n' >"$repo/scripts/check.sh"
printf 'Statut : en cours\nSession : autre\n' >"$repo/docs/missions/m.md"
expect_silent "mission d'une autre session : no-op" mission-gate.sh "$(gate_input e)"
printf 'Statut : en cours\nSession : f\n' >"$repo/docs/missions/m.md"
expect_block "mission de cette session : contrôlée" f "ne passe pas"
gate_input() { jq -nc --arg c "$tmp" --arg s "$1" '{hook_event_name: "Stop", session_id: $s, cwd: $c}'; }
expect_block "session ouverte au-dessus du dépôt : contrôlée" f "$repo"
expect_silent "au-dessus du dépôt, autre session : no-op" mission-gate.sh "$(gate_input e)"

echo "→ profil autonome"
target="$tmp/claude"
profile_install() {
  CLAUDE_CONFIG_DIR="$target" CLAUDE_PROFILE=autonome FORGEJO_URL=https://forge.test \
    "$REPO/install.sh" --dry-run --no-plugins >/dev/null &&
    jq --arg forgejo https://forge.test --argjson skip_bypass "$1" -f "$REPO/profiles/autonome.jq" "$REPO/settings.json"
}
rendered="$(profile_install true)"
profile_expect() { if jq -e "$2" <<<"$rendered" >/dev/null 2>&1; then pass "$1"; else fail "$1"; fi; }
profile_expect "aucune règle ask" '.permissions | has("ask") | not'
profile_expect "refus au lieu d'une demande" '.permissions.denyInsteadOfPrompting'
profile_expect "règles deny conservées" '.permissions.deny | index("Bash(git push --force *)")'
# shellcheck disable=SC2016 # $defaults est un littéral
profile_expect "\$defaults gardé dans chaque liste" '[.autoMode[] | index("$defaults")] | all(. != null)'
profile_expect "Forgejo déclaré" '.autoMode.environment | any(contains("https://forge.test"))'
profile_expect "accord bypass conservé" '.skipDangerousModePermissionPrompt'

echo "→ settings.json ↔ scripts"
while read -r command; do
  script="${command/\$HOME\/.claude\/hooks\//$HOOKS/}"
  if [[ -x "$script" ]]; then pass "$(basename "$script") référencé et exécutable"; else fail "commande de hook sans script exécutable : $command"; fi
done < <(jq -r '.hooks[][] | .hooks[] | .command' "$REPO/settings.json")

if (( failures == 0 )); then
  echo "✓ Tous les tests passent"
  exit 0
fi
echo "✗ $failures échec(s)"
exit 1
