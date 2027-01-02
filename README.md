# my-claude-config

Ma configuration Claude Code : instructions globales, permissions, hooks, skills et plugins, versionnés ici et déployés par liens symboliques dans `~/.claude`.

Construite le 2026-09-13 à partir de l'analyse de la config de Cyril Moron et de mon usage réel : voir [l'audit initial](docs/audits/2026-09-13-audit-initial.md).

## Installer

Prérequis : `claude`, `git`, `jq` ; `uv` pour le formatage Python ; `shellcheck` pour la vérification ; les clés d'API des serveurs [MCP](#mcp) exportées dans l'environnement.

```bash
./install.sh --dry-run   # aperçu, sans rien modifier
./install.sh             # déploiement ; ce qui occupait une place gérée part dans ~/.claude/backups/
```

Relançable sans risque après chaque modification. Redémarrer Claude Code ensuite.

| Machine | Commande |
|---|---|
| Poste WSL2, hôte `piserv` | `./install.sh` |
| Conteneur `piserv-dev` | `CLAUDE_PROFILE=autonome ./install.sh`, avec `FORGEJO_URL` exportée ([profil autonome](#profil-autonome)) |

Mettre à jour une machine déjà installée :

```bash
git status -sb           # sur main, sans modification de fichiers suivis
git pull --ff-only
./install.sh             # même commande que dans le tableau ci-dessus
scripts/check-drift.sh   # attendu : « Aucune dérive »
```

Puis connecter 21st.dev par `/mcp` (compte requis), une fois par machine.

## Structure

```
CLAUDE.md        instructions globales, chargées à chaque session
settings.json    modèle, langue, attribution, permissions, hooks, plugins
statusline.sh    barre d'état : modèle, % de contexte, tokens restants
profiles/        settings.json dérivés (autonome : conteneur piserv-dev)
hooks/           scripts des hooks, liés en ~/.claude/hooks
skills/          un dossier par skill, lié dans ~/.claude/skills ; external.tsv liste les skills tiers
mcp/             serveurs MCP, enregistrés en scope user par install.sh
scripts/         vérification (check-drift, test-hooks) et mesure (usage-stats)
docs/adr/        décisions dures à inverser
docs/audits/     audits datés de la config
.githooks/       pre-commit : check-drift en mode --repo-only
```

## Skills

| Skill | Invocation | Rôle |
|---|---|---|
| `commit` | `/commit` | Commit Conventional Commits en français, court, sans push |
| `reprise` | `/reprise` | Reprendre un projet : état git, plan, prochaines étapes |
| `audit-config` | `/audit-config` | Audit daté de cette config, appuyé sur l'usage réel |
| `mission` | modèle ou `/mission` | Une validation (taille, plan, critères), puis exécution autonome en TDD jusqu'à la PR |
| `claude-config` | modèle | Modifier cette config ; décider où ranger une règle |
| `prep-issue-solve` | modèle ou `/prep-issue-solve` | Traiter une issue GitHub jusqu'au commit, PR préparée sans push |
| `ui-ux-design` | modèle ou `/ui-ux-design` | Point d'entrée UI/UX : quelle direction, quels composants, quelle animation parmi les outils installés |
| `stack-ts` | modèle, fichiers TS | Gestionnaire selon le lockfile, Vitest, Prisma, ESLint |
| `stack-python` | modèle, fichiers Python | uv, FastAPI, Alembic, pytest, ruff |
| `stack-java` | modèle, fichiers Java | Maven, JUnit 5, périmètre Java 17 |
| `stack-ue5-wsl` | modèle, projet UE5 | Build par cmd.exe, éditeur et MCP Unreal depuis WSL |

### Mission

Le skill `mission` prend en charge une tâche de taille M ou plus avec un seul accord, au début :

1. **Cadrer** : il écrit `docs/missions/<date>-<slug>.md` dans le projet (plan, critères de fin, budget, accès testés), puis attend ma validation.
2. **Exécuter** : en TDD. Le hook `mission-gate` relance Claude tant que `scripts/check.sh` du projet échoue, trois fois au plus. Budget atteint ou accès manquant : la mission passe en « bloquée ».
3. **Livrer** : il pousse la branche de travail et ouvre la PR. La fusion me revient.

La validation couvre le push et la PR, mais hors profil autonome les règles `ask` demandent encore confirmation à ce moment-là. Voir [ADR-0004](docs/adr/0004-mission-autonome.md).

## Skills tiers

Copiés en global dans `~/.claude/skills` par `install.sh`, depuis les dépôts GitHub listés dans `skills/external.tsv`. Mise à jour : supprimer le dossier du skill, puis relancer `install.sh`.

| Skill | Dépôt GitHub |
|---|---|
| `shadcn` | `shadcn-ui/ui` |
| `magic-ui` | `magicuidesign/magicui` |
| `react-bits` | `DavidHDev/react-bits` |
| `fluid-functionalism` | `mickadesign/fluid-functionalism` |
| `motion` | `motiondivision/ai-kit` (contenu servi par le MCP `motion`) |

## Hooks

| Script | Événement | Rôle |
|---|---|---|
| `session-close.sh` | `UserPromptSubmit` | Sur « à demain », « bonne nuit »… : rappelle de mettre le plan à jour et de proposer une évolution de la config |
| `format-python.sh` | `PostToolUse` (Write, Edit) | `ruff format` + tri des imports si le projet configure ruff |
| `mission-gate.sh` | `Stop` | Mission de la session en cours : `scripts/check.sh` doit passer avant de rendre la main |
| `notify.sh` | `Notification` (permission, attente) | Notification Windows Terminal (OSC 9) |

## Plugins

| Plugin | Rôle |
|---|---|
| `mattpocock-skills@claude-plugins-official` | grilling, tdd, diagnosing-bugs, domain-modeling, code-review, writing-for-agents |
| `superpowers@claude-plugins-official` | Flux M et L+ : brainstorming, writing-plans, subagent-driven-development |
| `frontend-design@claude-plugins-official` | Direction visuelle des interfaces |
| `interface-design@interface-design` | Craft d'interface produit : design, revue, deslop (marketplace GitHub `Dammyjay93/interface-design`) |
| `clangd-lsp@claude-plugins-official` | LSP clangd pour C et C++ |
| `impeccable@impeccable` | Design, audit et polissage de frontend ; hooks sur `SessionStart`, `Edit`/`Write` et `Stop` (marketplace GitHub `pbakaus/impeccable`) |
| `taste-skill@taste-skill` | Sites et landing pages distinctifs, rédaction d'interface (marketplace GitHub `Leonxlnx/taste-skill`) |
| `gsap-skills@gsap-skills` | Animations GSAP : timelines, ScrollTrigger, plugins (marketplace GitHub `greensock/gsap-skills`) |
| `21st@21st-dev` | Recherche de composants 21st.dev ; MCP à connecter par `/mcp` (marketplace GitHub `21st-dev/magic-mcp`) |

Le routage entre les deux premiers vit dans `CLAUDE.md` (« Un skill par besoin ») ; voir [ADR-0003](docs/adr/0003-superpowers-et-mattpocock-a-la-carte.md). Celui des outils UI/UX vit dans le skill `ui-ux-design`.

## MCP

| Serveur | Endpoint | Rôle |
|---|---|---|
| `context7` | `https://mcp.context7.com/mcp` (HTTP) | Doc et exemples à jour d'une bibliothèque tierce, par version |
| `motion` | `https://mcp.motion.dev` (HTTP) | Doc, exemples et skills d'animation Motion, sans compte |
| `ui-skills` | `https://www.ui-skills.com/mcp` (HTTP) | Catalogue de skills d'interface, sans compte |

Déclarés dans `mcp/servers.json` au format standard `mcpServers` (portable vers un autre client, cf. [ADR-0001](docs/adr/0001-config-claude-dediee-compatible-my-multi-cli-config.md)). `install.sh` les enregistre en scope `user`, c'est-à-dire dans `~/.claude.json`, donc actifs dans tous mes projets : `settings.json` n'accepte pas de bloc `mcpServers`.

Aucune clé d'API dans le dépôt : l'entrée référence `${CONTEXT7_API_KEY}`, que Claude Code résout depuis l'environnement de la session. À poser une fois (clé gratuite sur [context7.com/dashboard](https://context7.com/dashboard)) :

```bash
echo 'export CONTEXT7_API_KEY=…' >> ~/.bashrc   # puis rouvrir le shell et redémarrer Claude Code
```

`claude mcp list` doit afficher `context7: … ✔ Connected` ; un `401` signale une clé absente ou invalide, `check-drift.sh` signale la variable manquante.

## Permissions

Mode `auto`. Build, tests et git local sont pré-autorisés. Push, PR, `gh api`, `ssh`, `docker compose down` et `sudo` demandent toujours validation. Force-push, `rm -rf` de la racine ou du home, et édition des `.env` sont interdits. Voir [ADR-0002](docs/adr/0002-permissions-allowlist-et-ask.md).

### Profil autonome

`CLAUDE_PROFILE=autonome ./install.sh` (conteneur `piserv-dev`) génère `~/.claude/settings.json` avec `profiles/autonome.jq` au lieu de le lier : plus de règle `ask`, les `deny` restent, le classifieur du mode `auto` juge le reste, et ce qui demanderait encore un accord est refusé (`denyInsteadOfPrompting`, Claude Code ≥ 2.1.319). `FORGEJO_URL`, lue dans l'environnement, déclare la forge de confiance. Garder `CLAUDE_PROFILE` exportée : sans elle, `check-drift.sh` signale une fausse dérive et `install.sh` rétablit le lien. `settings.json` y est une copie : relancer `install.sh` après chaque modification. Voir [ADR-0004](docs/adr/0004-mission-autonome.md).

## Maintenir

- `scripts/check-drift.sh` : README, dépôt et `~/.claude` disent la même chose ; lancé en pre-commit.
- `scripts/test-hooks.sh` : chaque hook sur des entrées d'exemple, dont des phrases réelles de mon historique.
- `/audit-config` : audit mensuel ; `scripts/usage-stats.sh` fournit les chiffres.
- Transcripts conservés 90 jours (`cleanupPeriodDays`) pour que les audits aient de la matière.

## Remerciements

Un grand merci à **Cyril Moron** ([@cmoron](https://github.com/cmoron)) : sa configuration [cmoron/claude-config](https://github.com/cmoron/claude-config) a servi de base à celle-ci. Son déploiement par liens, son échelle d'effort, son principe « skills = compétences, agents = métiers » et ses audits datés dans `docs/audits/` ont été analysés en profondeur, puis adaptés à mon usage. Le détail de ce qui a été repris, corrigé ou laissé de côté est dans [l'audit initial](docs/audits/2026-09-13-audit-initial.md).
