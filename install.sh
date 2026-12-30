#!/usr/bin/env bash
# install.sh — déploie my-claude-config dans ~/.claude : liens symboliques, plugins,
# et serveurs MCP de mcp/servers.json enregistrés en scope user.
# Idempotent : relancer après chaque modification. Ce qui occupait déjà une place
# gérée (fichier réel, autre lien) est déplacé dans ~/.claude/backups/, jamais supprimé.
# Options : --dry-run (affiche sans rien modifier), --no-plugins (saute les plugins).
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
BACKUP="$TARGET/backups/my-claude-config-$(date +%Y%m%d-%H%M%S)"
DRY_RUN=false
WITH_PLUGINS=true

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=true ;;
    --no-plugins) WITH_PLUGINS=false ;;
    *) echo "option inconnue : $arg" >&2; exit 2 ;;
  esac
done

run() {
  if $DRY_RUN; then
    printf '    (dry-run) %s\n' "$*"
  else
    "$@"
  fi
}

# Fait de $2 un lien vers $1 ; sauvegarde ce qui s'y trouvait si ce n'est pas déjà ce lien.
link() {
  local src="$1" dest="$2" rel="${2#"$TARGET"/}"
  if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
    printf '  = %s\n' "$rel"
    return
  fi
  if [[ -e "$dest" || -L "$dest" ]]; then
    run mkdir -p "$(dirname "$BACKUP/$rel")"
    run mv "$dest" "$BACKUP/$rel"
    printf '  ↪ %s sauvegardé dans %s\n' "$rel" "${BACKUP#"$TARGET"/}"
  fi
  run ln -s "$src" "$dest"
  printf '  ✓ %s\n' "$rel"
}

# Copie dans $3 le dossier $2 du dépôt GitHub $1, sans télécharger le reste du dépôt.
fetch_skill() {
  local source="$1" path="$2" dest="$3" clone status=0
  clone="$(mktemp -d)"
  git clone --quiet --depth 1 --filter=blob:none --sparse "https://github.com/$source.git" "$clone" </dev/null &&
    git -C "$clone" sparse-checkout set "$path" </dev/null &&
    [[ -f "$clone/$path/SKILL.md" ]] &&
    cp -r "$clone/$path" "$dest" || status=1
  rm -rf "$clone"
  return "$status"
}

# Génère $TARGET/settings.json avec profiles/$1.jq : un lien ne permet pas de retirer des règles.
render_settings() {
  local filter="$REPO/profiles/$1.jq" dest="$TARGET/settings.json" skip_bypass=false rendered
  [[ -f "$filter" ]] || { echo "profil inconnu : $1" >&2; exit 2; }
  # Accord déjà donné au mode bypass : le perdre rebloquerait le serveur au redémarrage.
  if [[ -f "$dest" ]]; then
    skip_bypass="$(jq '.skipDangerousModePermissionPrompt == true' "$dest")"
  fi
  rendered="$(jq --arg forgejo "${FORGEJO_URL:-}" --argjson skip_bypass "$skip_bypass" -f "$filter" "$REPO/settings.json")"
  if $DRY_RUN; then
    printf '    (dry-run) settings.json généré, profil %s\n' "$1"
    return
  fi
  rm -f "$dest.tmp"
  printf '%s\n' "$rendered" >"$dest.tmp"
  if [[ -f "$dest" && ! -L "$dest" ]] && ! cmp -s "$dest" "$dest.tmp"; then
    mkdir -p "$BACKUP"
    cp "$dest" "$BACKUP/settings.json"
  fi
  mv -f "$dest.tmp" "$dest"
  printf '  ✓ settings.json (profil %s)\n' "$1"
}

# Retire de $1 les liens qui pointent dans le dépôt vers une cible disparue.
prune() {
  local dir="$1" entry
  [[ -d "$dir" ]] || return 0
  for entry in "$dir"/*; do
    [[ -L "$entry" && ! -e "$entry" && "$(readlink "$entry")" == "$REPO"/* ]] || continue
    run rm "$entry"
    printf '  ✗ lien mort retiré : %s\n' "${entry#"$TARGET"/}"
  done
}

echo "→ Dépôt : $REPO"
echo "→ Cible : $TARGET"
if $DRY_RUN; then echo "→ Dry-run : aucune modification"; fi
run mkdir -p "$TARGET/skills"

echo "→ Fichiers"
for name in CLAUDE.md statusline.sh hooks; do
  link "$REPO/$name" "$TARGET/$name"
done
if [[ -n "${CLAUDE_PROFILE:-}" ]]; then
  render_settings "$CLAUDE_PROFILE"
else
  link "$REPO/settings.json" "$TARGET/settings.json"
fi

echo "→ Skills"
prune "$TARGET/skills"
for dir in "$REPO"/skills/*/; do
  name="$(basename "$dir")"
  link "$REPO/skills/$name" "$TARGET/skills/$name"
done

echo "→ Skills tiers (skills/external.tsv)"
while IFS=$'\t' read -r source path; do
  name="$(basename "$path")"
  if [[ -e "$TARGET/skills/$name" ]]; then
    printf '  = skills/%s\n' "$name"
  elif run fetch_skill "$source" "$path" "$TARGET/skills/$name"; then
    printf '  ✓ skills/%s\n' "$name"
  else
    printf '  ⚠ skills/%s : échec depuis %s, relancer install.sh\n' "$name" "$source" >&2
  fi
done <"$REPO/skills/external.tsv"

echo "→ Hook git du dépôt (pre-commit : check-drift)"
if [[ "$(git -C "$REPO" config --get core.hooksPath || true)" == ".githooks" ]]; then
  echo "  = core.hooksPath"
else
  run git -C "$REPO" config core.hooksPath .githooks
  echo "  ✓ core.hooksPath = .githooks"
fi

if $WITH_PLUGINS; then
  echo "→ Plugins (enabledPlugins de settings.json)"
  if ! command -v claude >/dev/null; then
    echo "  ⚠ CLI claude introuvable : relancer install.sh une fois Claude Code installé"
  else
    # Marketplaces tierces d'abord : sans elles, l'installation de leurs plugins échoue.
    known="$(claude plugin marketplace list 2>/dev/null || true)"
    while read -r name repo; do
      if grep -qE "❯ $name\$" <<<"$known"; then
        printf '  = marketplace %s\n' "$name"
      else
        run claude plugin marketplace add "$repo"
        printf '  ✓ marketplace %s\n' "$name"
      fi
    done < <(jq -r '.extraKnownMarketplaces // {} | to_entries[] | select(.value.source.source == "github") | "\(.key) \(.value.source.repo)"' "$REPO/settings.json")
    installed="$(claude plugin list 2>/dev/null || true)"
    while read -r plugin; do
      if grep -qF "$plugin" <<<"$installed"; then
        printf '  = %s\n' "$plugin"
      else
        run claude plugin install "$plugin"
        printf '  ✓ %s\n' "$plugin"
      fi
    done < <(jq -r '.enabledPlugins // {} | to_entries[] | select(.value) | .key' "$REPO/settings.json")
  fi
fi

echo "→ MCP (mcp/servers.json, scope user)"
if ! command -v claude >/dev/null; then
  echo "  ⚠ CLI claude introuvable : relancer install.sh une fois Claude Code installé"
else
  # Réenregistrement de ce qui est déjà en place : la déclaration du dépôt fait foi,
  # et la CLI n'expose pas les en-têtes d'un serveur enregistré, donc rien à comparer.
  registered="$(claude mcp list 2>/dev/null || true)"
  while IFS=$'\t' read -r name entry; do
    [[ -n "$name" ]] || continue
    if grep -q "^$name:" <<<"$registered"; then
      run claude mcp remove "$name" --scope user
      mark='↻'
    else
      mark='✓'
    fi
    run claude mcp add-json --scope user "$name" "$entry"
    printf '  %s %s\n' "$mark" "$name"
  done < <(jq -r '.mcpServers // {} | to_entries[] | "\(.key)\t\(.value | tojson)"' "$REPO/mcp/servers.json")
fi

echo "✓ Terminé. Redémarre Claude Code pour charger la config."
