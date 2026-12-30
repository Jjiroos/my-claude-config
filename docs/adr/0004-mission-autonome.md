# Mission autonome : une validation, puis des contrôles à la place des prompts

Dans le conteneur `piserv-dev`, `install.sh` génère un `settings.json` dérivé (`CLAUDE_PROFILE=autonome`) sans règles `ask`, en mode `auto`, avec `denyInsteadOfPrompting`. Les règles `ask` demandent en effet une validation même en `bypassPermissions` : héritées du poste WSL2, elles bloquaient des sessions sans personne devant. Le poste garde l'ADR-0002 inchangé. L'arrêt est tenu par le hook `mission-gate` (`scripts/check.sh` doit passer), le périmètre par le plan validé.

## Considered Options

- **`bypassPermissions` sans `ask`** : la doc le réserve aux environnements isolés sans accès internet. Celui-ci a internet et des tokens de forge : une instruction piégée, lue dans une page ou une dépendance, pourrait les exfiltrer sans contrôle. Retirer les tokens de forge ne suffit pas, l'identifiant Claude de `~/.claude` et le code restent lisibles ; il faudrait aussi filtrer le réseau sortant. Reste possible par `RC_PERMISSION_MODE`.
- **Retirer les `ask` partout** : le poste WSL2 a accès à SSH et à la prod.

## Consequences

- Un refus ne bloque plus la session : Claude cherche une autre voie, et le tour s'arrête après vingt refus d'affilée.
- `AskUserQuestion` et le mode plan disparaissent du conteneur : les questions passent en texte.
- Le budget d'une mission est une consigne du skill, pas un verrou.
- Le classifieur et les règles Bash ne sont pas une frontière : `main` se protège côté forge, sans contournement possible pour `claude-bot`.
