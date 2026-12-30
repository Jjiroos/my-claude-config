# Mission autonome : une validation, puis des contrôles à la place des prompts

Dans le conteneur `piserv-dev`, `install.sh` génère un `settings.json` dérivé (`CLAUDE_PROFILE=autonome`) sans règles `ask`, en mode `auto`. Les règles `ask` demandent en effet une validation même en `bypassPermissions` : héritées du poste WSL2, elles bloquaient des sessions sans personne devant. Le poste garde l'ADR-0002 inchangé. L'arrêt est tenu par le hook `mission-gate` (`scripts/check.sh` doit passer), le périmètre par le plan validé.

## Considered Options

- **`bypassPermissions` sans `ask`** : zéro prompt, mais la doc le réserve aux conteneurs sans accès internet, et celui-ci porte des tokens de forge. Reste possible par `RC_PERMISSION_MODE`.
- **Retirer les `ask` partout** : le poste WSL2 a accès à SSH et à la prod.

## Consequences

- Trois refus d'affilée du classifieur, ou vingt au total, ramènent un prompt.
- Le classifieur et les règles Bash ne sont pas une frontière : `main` se protège côté forge, sans contournement possible pour `claude-bot`.
