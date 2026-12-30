# Profil « autonome » : settings.json du conteneur piserv-dev, dérivé de celui du dépôt.
# Les règles `ask` à motif demandent une validation même en auto et en bypassPermissions :
# elles disparaissent ici, et le classifieur du mode auto prend le relais. Les `deny` restent.
# denyInsteadOfPrompting : ce qui demanderait encore un accord est refusé, la session continue.
del(.permissions.ask)
| .permissions.defaultMode = "auto"
| .permissions.denyInsteadOfPrompting = true
| .autoMode = {
    environment: (
      ["$defaults",
       "Host containment: conteneur de dev jetable, sans montage de l'hôte ; démon Docker rootless séparé",
       "Source control: github.com/Jjiroos et ses dépôts"]
      + (if $forgejo == "" then [] else ["Source control: \($forgejo) et ses dépôts"] end)),
    allow: ["$defaults",
      "Pousser une branche de travail feat/*, fix/* ou chore/* vers le remote du dépôt en cours, et y ouvrir ou mettre à jour sa PR"],
    soft_deny: ["$defaults",
      "Pousser sur main ou master, fusionner une PR, pousser un tag ou publier une release : demande explicite de l'utilisateur"]
  }
| if $skip_bypass then .skipDangerousModePermissionPrompt = true else . end
