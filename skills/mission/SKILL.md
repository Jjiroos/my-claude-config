---
name: mission
description: Prendre une tâche en charge de bout en bout avec une seule validation — taille, plan et critères de fin d'abord, puis exécution autonome en TDD jusqu'à la PR. Charger quand l'utilisateur décrit une tâche à réaliser de taille M ou plus, ou demande de travailler sans interruption.
---

# Mission

Une seule validation, au début. Tout ce qui pourrait t'arrêter ensuite se règle avant elle.

## 1. Cadrer

1. Explore le dépôt en lecture, puis donne la taille (XS à L+) et ce qui la justifie. XS et S : pas de mission, applique l'échelle d'effort.
2. Pose en une fois les questions dont la réponse change le plan.
3. Écris `docs/missions/<date>-<slug>.md` :

```markdown
# <titre>
Statut : à valider
Taille : M | L+ — <pourquoi> — coût estimé : <tokens, durée>
Remote : <sortie de git remote -v, forge visée>

## Résultat attendu
## Hors périmètre
## Critères de fin
- [ ] <critère vérifiable> → <commande qui le prouve>
## Étapes
1. <test qui échoue> → <code qui le fait passer>
## Accès nécessaires
<secrets, services, domaines, dépôts ; chacun testé maintenant>
## Journal
```

4. Teste chaque accès maintenant (`git ls-remote`, service, registre). Un accès manquant se demande ici.
5. Présente un résumé court et une ligne `/goal` prête à coller, bornée (« … ou arrêt après N tours »). Attends la validation.

## 2. Exécuter

La validation couvre tout le plan : les étapes, les commits, le push de la branche de travail et l'ouverture de sa PR. Elle remplace les points d'accord des skills superpowers (section de design, spec, choix du mode d'exécution).

- Passe le statut à `en cours` : le hook `mission-gate` exige alors que `scripts/check.sh` passe avant de rendre la main.
- Chaque étape en TDD : écris le test, lance-le, constate l'échec pour la bonne raison, commite-le (`test:`), code le minimum, relance, commite (`feat:` ou `fix:`).
- Un test validé ne s'affaiblit pas. S'il est faux, corrige-le dans un commit séparé et explique-le au journal.
- Ambiguïté en route : choisis l'option réversible la plus simple, note-la au journal, continue.
- Action refusée : cherche une autre voie légitime, sans contourner le refus. Sinon, avance sur les étapes indépendantes.
- Dépendances : `context7` pour l'API de la version installée ; vulnérabilités par l'audit de l'écosystème (`pnpm audit`, `uvx pip-audit`, `cargo audit`, `osv-scanner` pour Maven), lancé par `scripts/check.sh`.

Arrête-toi (`Statut : bloquée`, raison au journal) seulement si la suite est irréversible, touche la prod, sort du périmètre validé ou exige un accès absent.

## 3. Livrer

1. `scripts/check.sh` vert, puis revue par un sous-agent neuf : le diff contre les critères de fin ; il signale les écarts de correction, pas de style.
2. Corrige, relance, coche chaque critère avec sa preuve, passe le statut à `terminée`.
3. Vérifie `git remote -v`, pousse la branche, ouvre la PR : `gh` sur GitHub, API sur Forgejo.
4. Rapport : résultat, preuves, décisions prises seul, points non vérifiés. La fusion reste à l'utilisateur.
