---
name: ui-ux-design
description: Point d'entrée UI/UX design. Choisit la direction visuelle, la bibliothèque de composants et l'outil d'animation d'une interface web. Charger avant de créer ou refondre une page, un composant ou un dashboard, et quand on cite shadcn, Magic UI, Aceternity, React Bits, Uiverse, Rare UI, Fluid Functionalism, GSAP, Motion ou 21st.dev.
---

# UI/UX design

Une interface se compose d'**une** direction, **une** base de composants et **une** bibliothèque d'animation. Chaque ajout au-delà doit répondre à un besoin que les trois premiers ne couvrent pas. Ce que le projet utilise déjà l'emporte sur les tableaux ci-dessous.

## 1. Direction : un seul skill

| Besoin | Skill |
|---|---|
| Site, landing page, portfolio | `taste-skill:design-taste-frontend` |
| Dashboard, outil, écran de réglages | `interface-design:interface-design` |
| Critique, audit ou polissage de l'existant | `impeccable:impeccable` |
| Textes d'interface | `taste-skill:taste-copywriting` |
| Besoin pointu hors de cette liste | MCP `ui-skills` : `list_skills`, puis `get_skill` |

## 2. Composants

React et Tailwind requis. `shadcn` est la base ; les autres fournissent des pièces isolées, copiées dans le projet par `npx shadcn@latest add <item>`.

| Bibliothèque | Pour | Accès |
|---|---|---|
| shadcn/ui | Formulaires, tableaux, dialogues | skill `shadcn` |
| Fluid Functionalism | Mêmes composants, mouvement à ressorts | skill `fluid-functionalism`, `@fluid/<nom>` |
| Magic UI | Effets de landing page | skill `magic-ui`, `@magicui/<nom>` |
| React Bits | Fonds animés, textes, galeries | skill `react-bits`, `@react-bits/<nom>` |
| Aceternity UI | Héros et blocs spectaculaires | `@aceternity/<nom>`, catalogue `https://ui.aceternity.com/llms.txt` |
| Rare UI | Micro-composants originaux | `swamimalode07/rare-ui/<nom>`, catalogue `public/r/registry.json` de ce dépôt GitHub |
| 21st.dev | Chercher parmi les composants de la communauté | plugin `21st` (compte requis) |
| Uiverse | Boutons, loaders, cartes en HTML/CSS pur | copie depuis `https://uiverse.io` ou le dépôt GitHub `uiverse-io/galaxy` |

Hors React : Uiverse, et les animations ci-dessous. Une bibliothèque se vérifie dans son catalogue avant d'être citée ; certaines mêlent gratuit et Pro payant.

## 3. Animation

| Besoin | Outil |
|---|---|
| États, entrées et sorties, gestes, layout (React, Vue, JS) | Motion : skill `motion` et MCP `motion` |
| Timelines, scroll scénarisé, SVG, texte découpé | GSAP : skills `gsap-skills:*` |

Une transition CSS suffit pour un simple survol.

## Terminé quand

- les couleurs, rayons et polices des pièces importées viennent des tokens du projet ;
- `prefers-reduced-motion` est respecté ;
- la page a été vue en mobile et en desktop, ou est annoncée « non vérifiée ».
