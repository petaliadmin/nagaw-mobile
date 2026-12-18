import 'models.dart';

/// Droits par rôle, repris de `packages/shared/src/permissions.ts` (nagaw-business).
/// L'app s'en sert pour n'afficher que les actions possibles ; le serveur
/// revérifie chaque opération.
enum Perm {
  stockReceive, // arrivages
  stockMove, // pertes, inventaires (ADR-036)
  customersManage, // clients, remboursements
  salesReadAll, // ventes de toute la boutique
  salesCancel,
  statsRead, // rapports de la boutique
  treasuryRead, // caisse du jour, dépenses
  treasuryManage, // clôture, nouvelle dépense
  documentsRead, // factures
  documentsManage, // créer une facture
}

const _manager = {
  Perm.stockReceive,
  Perm.stockMove,
  Perm.customersManage,
  Perm.salesReadAll,
  Perm.salesCancel,
  Perm.statsRead,
  Perm.treasuryRead,
  Perm.treasuryManage,
  Perm.documentsRead,
  Perm.documentsManage,
};

const _seller = {
  Perm.stockReceive,
  Perm.customersManage,
  Perm.documentsRead,
};

extension SellerPermissions on Seller {
  bool can(Perm perm) => switch (role) {
        SellerRole.proprietaire || SellerRole.gerant => _manager.contains(perm),
        SellerRole.vendeur => _seller.contains(perm),
      };
}
