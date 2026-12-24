// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

/// @title CertiChainSecurise — Version corrigée et durcie de CertiChain
/// @notice Préserve toutes les fonctionnalités métier tout en corrigeant les failles F1 à F13
contract CertiChainSecurise {
    // ==============================================
    // ERREURS PERSONNALISÉES (Gas-efficient, Solidity >= 0.8.4)
    // ==============================================
    error NonAdministrateur(address appelant);
    error NonAdminEnAttente(address appelant);
    error EtablissementNonAccredite(address appelant);
    error EtablissementDejaEnregistre(address compte);
    error EtablissementInexistant(address compte);
    error CertificatDejaExistant(string idCertificat);
    error CertificatInexistant(string idCertificat);
    error CertificatDejaRevoque(string idCertificat);
    error NonEmetteurDuCertificat(address appelant, address emetteur);
    error CertificatImmuable();
    error AdresseNulleInterdite();
    error ChaineVideInterdite(string champ);

    // ==============================================
    // STRUCTURES DE DONNÉES
    // ==============================================
    struct Etablissement {
        string nom;
        string adresse;
        bool estAccredite;
        bool existe; // [FIX F7/F11] Permet de distinguer un établissement enregistré d'une entrée vide
    }

    struct Certificat {
        string intitule;
        string nomApprenant;
        address adresseApprenant;
        uint256 dateEmission;
        string etablissementNom;
        address etablissementAdresse;
        bool estRevoque;
        string motifRevocation;
        bool existe; // [FIX F6/F9/F11] Garantit l'existence réelle et l'unicité d'un certificat
    }

    // ==============================================
    // VARIABLES D'ÉTAT
    // ==============================================
    address public administrateur;
    address public administrateurEnAttente; // [FIX F8] Transfert d'administration en deux étapes

    mapping(address => Etablissement) public etablissements;
    mapping(string => Certificat) public certificats;
    string[] public listeCertificats;

    // [FIX F12] Index direct par apprenant pour éviter la double boucle non bornée (DoS)
    mapping(address => string[]) private certificatsParApprenant;

    // ==============================================
    // ÉVÉNEMENTS (Traçabilité complète avec champs indexés — [FIX F13])
    // ==============================================
    event EtablissementEnregistre(address indexed compte, string nom, string adresse);
    event AccreditationModifiee(address indexed compte, bool nouveauStatut);
    event CertificatEmis(
        string indexed idCertificatHash,
        string idCertificat,
        string intitule,
        address indexed apprenant,
        address indexed etablissement
    );
    event CertificatRevoque(
        string indexed idCertificatHash,
        string idCertificat,
        string motif,
        address indexed revoquePar
    );
    event TransfertAdministrationInitie(
        address indexed ancienAdmin,
        address indexed nouveauAdminEnAttente
    );
    event AdministrationTransferee(
        address indexed ancienAdmin,
        address indexed nouveauAdmin
    );

    // ==============================================
    // MODIFICATEURS DE CONTRÔLE D'ACCÈS
    // ==============================================

    // [FIX F1/F7/F8] Restreint les fonctions d'administration à l'administrateur légitime
    modifier onlyAdmin() {
        if (msg.sender != administrateur) {
            revert NonAdministrateur(msg.sender);
        }
        _;
    }

    // [FIX F2] Restreint l'émission aux établissements enregistrés ET actuellement accrédités
    modifier onlyAccredited() {
        if (!etablissements[msg.sender].existe || !etablissements[msg.sender].estAccredite) {
            revert EtablissementNonAccredite(msg.sender);
        }
        _;
    }

    constructor() {
        administrateur = msg.sender;
    }

    // ==============================================
    // GESTION DES ÉTABLISSEMENTS
    // ==============================================

    /// @notice Enregistre un nouvel établissement accrédité (administrateur uniquement)
    function enregistrerEtablissement(
        address compte,
        string calldata nom,
        string calldata adresse
    ) external onlyAdmin {
        // [FIX F11] Validation stricte des entrées
        if (compte == address(0)) revert AdresseNulleInterdite();
        if (bytes(nom).length == 0) revert ChaineVideInterdite("nom");
        if (bytes(adresse).length == 0) revert ChaineVideInterdite("adresse");
        if (etablissements[compte].existe) revert EtablissementDejaEnregistre(compte);

        etablissements[compte] = Etablissement({
            nom: nom,
            adresse: adresse,
            estAccredite: true,
            existe: true
        });

        emit EtablissementEnregistre(compte, nom, adresse);
    }

    /// @notice Modifie le statut d'accréditation d'un établissement existant (administrateur uniquement)
    function modifierAccreditation(address compte, bool statut) external onlyAdmin {
        // [FIX F7/F11] Vérifie que l'établissement existe avant de modifier son statut
        if (!etablissements[compte].existe) revert EtablissementInexistant(compte);

        etablissements[compte].estAccredite = statut;

        // [FIX F13] Émission d'un événement pour la traçabilité
        emit AccreditationModifiee(compte, statut);
    }

    // ==============================================
    // ÉMISSION ET GESTION DES CERTIFICATS
    // ==============================================

    /// @notice Émet un nouveau certificat immuable pour un apprenant (établissement accrédité uniquement)
    function emettreCertificat(
        string calldata idCertificat,
        string calldata intitule,
        string calldata nomApprenant,
        address adresseApprenant
    ) external onlyAccredited {
        // [FIX F11] Validation stricte des entrées
        if (bytes(idCertificat).length == 0) revert ChaineVideInterdite("idCertificat");
        if (bytes(intitule).length == 0) revert ChaineVideInterdite("intitule");
        if (bytes(nomApprenant).length == 0) revert ChaineVideInterdite("nomApprenant");
        if (adresseApprenant == address(0)) revert AdresseNulleInterdite();

        // [FIX F6] Empêche les identifiants en double et l'écrasement silencieux
        if (certificats[idCertificat].existe) {
            revert CertificatDejaExistant(idCertificat);
        }

        certificats[idCertificat] = Certificat({
            intitule: intitule,
            nomApprenant: nomApprenant,
            adresseApprenant: adresseApprenant,
            dateEmission: block.timestamp,
            etablissementNom: etablissements[msg.sender].nom,
            etablissementAdresse: msg.sender,
            estRevoque: false,
            motifRevocation: "",
            existe: true
        });

        listeCertificats.push(idCertificat);
        // [FIX F12] Indexation directe par apprenant
        certificatsParApprenant[adresseApprenant].push(idCertificat);

        emit CertificatEmis(
            idCertificat,
            idCertificat,
            intitule,
            adresseApprenant,
            msg.sender
        );
    }

    /// @notice [FIX F3] Immuabilité absolue : un certificat émis ne peut jamais être modifié.
    /// @dev Conservée en tant que fonction rejetant systématiquement tout appel pour compatibilité ABI
    ///      avec CertiChain_Attaquant lors des tests de résistance (Étape 4). En production, supprimer cette fonction.
    function modifierCertificat(string calldata, string calldata) external pure {
        revert CertificatImmuable();
    }

    /// @notice [FIX F4/F10] Immuabilité et cohérence : un certificat ne peut jamais être supprimé.
    /// @dev Seule la révocation traçable est autorisée. Conservée en revert explicite pour l'Étape 4.
    function supprimerCertificat(string calldata) external pure {
        revert CertificatImmuable();
    }

    /// @notice Révoque un certificat existant (uniquement par l'établissement qui l'a émis)
    function revoquerCertificat(
        string calldata idCertificat,
        string calldata motif
    ) external {
        Certificat storage c = certificats[idCertificat];

        // [FIX F11] Vérifie l'existence, le statut actuel et la présence d'un motif
        if (!c.existe) revert CertificatInexistant(idCertificat);
        // [FIX F5] Seul l'établissement émetteur peut révoquer son propre certificat
        if (c.etablissementAdresse != msg.sender) {
            revert NonEmetteurDuCertificat(msg.sender, c.etablissementAdresse);
        }
        if (c.estRevoque) revert CertificatDejaRevoque(idCertificat);
        if (bytes(motif).length == 0) revert ChaineVideInterdite("motif");

        c.estRevoque = true;
        c.motifRevocation = motif;

        emit CertificatRevoque(idCertificat, idCertificat, motif, msg.sender);
    }

    // ==============================================
    // CONSULTATION ET VÉRIFICATION
    // ==============================================

    /// @notice Vérifie l'authenticité et la validité d'un certificat existant
    function verifierCertificat(string calldata idCertificat) external view returns (
        string memory intitule,
        string memory nomApprenant,
        address etablissement,
        uint256 dateEmission,
        bool estValide
    ) {
        Certificat storage c = certificats[idCertificat];

        // [FIX F9] Un identifiant inexistant ne doit JAMAIS être considéré comme valide
        if (!c.existe) revert CertificatInexistant(idCertificat);

        return (
            c.intitule,
            c.nomApprenant,
            c.etablissementAdresse,
            c.dateEmission,
            !c.estRevoque
        );
    }

    /// @notice Vérifie sans revert si un identifiant de certificat existe
    function certificatExiste(string calldata idCertificat) external view returns (bool) {
        return certificats[idCertificat].existe;
    }

    /// @notice Retourne tous les identifiants de certificats d'un apprenant en O(1) (sans double boucle)
    function obtenirCertificatsApprenant(address apprenant) external view returns (string[] memory) {
        // [FIX F12] Lecture directe depuis le mapping dédié
        return certificatsParApprenant[apprenant];
    }

    /// @notice Version paginée pour les apprenants possédant un grand nombre de certificats
    function obtenirCertificatsApprenantPagine(
        address apprenant,
        uint256 offset,
        uint256 limite
    ) external view returns (string[] memory) {
        string[] storage ids = certificatsParApprenant[apprenant];
        uint256 total = ids.length;
        if (offset >= total || limite == 0) {
            return new string[](0);
        }

        uint256 fin = offset + limite;
        if (fin > total) fin = total;
        uint256 taille = fin - offset;

        string[] memory page = new string[](taille);
        for (uint256 i = 0; i < taille; i++) {
            page[i] = ids[offset + i];
        }
        return page;
    }

    /// @notice Retourne le nombre total de certificats émis
    function nombreTotalCertificats() external view returns (uint256) {
        return listeCertificats.length;
    }

    // ==============================================
    // GESTION ADMINISTRATEUR (TRANSFERT EN DEUX ÉTAPES)
    // ==============================================

    /// @notice [FIX F8] Étape 1/2 : l'administrateur actuel propose un successeur
    function transfererAdministration(address nouveauAdmin) external onlyAdmin {
        if (nouveauAdmin == address(0)) revert AdresseNulleInterdite();

        administrateurEnAttente = nouveauAdmin;

        // [FIX F13] Traçabilité de la demande de transfert
        emit TransfertAdministrationInitie(administrateur, nouveauAdmin);
    }

    /// @notice [FIX F8] Étape 2/2 : le successeur désigné accepte le rôle d'administrateur
    function accepterAdministration() external {
        if (msg.sender != administrateurEnAttente) {
            revert NonAdminEnAttente(msg.sender);
        }

        address ancienAdmin = administrateur;
        administrateur = msg.sender;
        administrateurEnAttente = address(0);

        emit AdministrationTransferee(ancienAdmin, msg.sender);
    }
}
