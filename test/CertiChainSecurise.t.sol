// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import {Test} from "forge-std/Test.sol";
import {CertiChainSecurise} from "../src/CertiChain_Securise.sol";
import {CertiChainAttaquant} from "../src/CertiChain_Attaquant.sol";

/// @title Tests de résistance et de non-régression du contrat sécurisé (Étape 4)
/// @notice Prouve que toutes les attaques échouent (revert) et que les usages légitimes fonctionnent.
contract CertiChainSecuriseTest is Test {
    CertiChainSecurise public certichain;
    CertiChainAttaquant public attaquant;

    address public admin = makeAddr("admin");
    address public nouvelAdmin = makeAddr("nouvelAdmin");
    address public universiteA = makeAddr("tekup");
    address public universiteB = makeAddr("autreUniv");
    address public etudiant = makeAddr("karim");
    address public pirate = makeAddr("pirate");

    function setUp() public {
        vm.prank(admin);
        certichain = new CertiChainSecurise();

        // Enregistrement de deux universités légitimes par l'administrateur
        vm.startPrank(admin);
        certichain.enregistrerEtablissement(universiteA, "TEK-UP University", "Ariana, Tunisie");
        certichain.enregistrerEtablissement(universiteB, "INSAT", "Tunis, Tunisie");
        vm.stopPrank();

        // Émission d'un certificat légitime par universiteA
        vm.prank(universiteA);
        certichain.emettreCertificat(
            "CERT-2026-001",
            "Ingenieur Cybersecurite",
            "Karim SELMI",
            etudiant
        );

        // Réutilisation du MÊME contrat attaquant, pointé cette fois sur CertiChainSecurise
        vm.prank(pirate);
        attaquant = new CertiChainAttaquant(address(certichain));
    }

    // =========================================================================
    // PARTIE 1 — RÉSISTANCE AUX ATTAQUES (Réexécution de l'Étape 2)
    // =========================================================================

    function test_Bloque_F1_AutoEnregistrementRefuse() public {
        vm.prank(pirate);
        vm.expectRevert(
            abi.encodeWithSelector(
                CertiChainSecurise.NonAdministrateur.selector,
                address(attaquant)
            )
        );
        attaquant.attaqueF1_enregistrerFauxEtablissement("Fausse Univ", "Nowhere");
    }

    function test_Bloque_F2_FauxEtablissementNePeutPasEmettre() public {
        vm.prank(pirate);
        vm.expectRevert(
            abi.encodeWithSelector(
                CertiChainSecurise.EtablissementNonAccredite.selector,
                address(attaquant)
            )
        );
        attaquant.attaqueF2_emettreFauxCertificat(
            "FAKE-001",
            "Doctorat en Blockchain",
            "Usurpateur",
            pirate
        );
    }

    function test_Bloque_F2_UniversiteDesaccrediteeNePeutPlusEmettre() public {
        vm.prank(admin);
        certichain.modifierAccreditation(universiteA, false);

        vm.prank(universiteA);
        vm.expectRevert(
            abi.encodeWithSelector(
                CertiChainSecurise.EtablissementNonAccredite.selector,
                universiteA
            )
        );
        certichain.emettreCertificat("CERT-2026-002", "Master", "Karim SELMI", etudiant);
    }

    function test_Bloque_F3_CertificatNePeutPasEtreModifie() public {
        vm.prank(pirate);
        vm.expectRevert(CertiChainSecurise.CertificatImmuable.selector);
        attaquant.attaqueF3_modifierCertificat("CERT-2026-001", "Diplome Falsifie");

        // Même l'université émettrice ne peut pas modifier un certificat émis
        vm.prank(universiteA);
        vm.expectRevert(CertiChainSecurise.CertificatImmuable.selector);
        certichain.modifierCertificat("CERT-2026-001", "Modification Interne");
    }

    function test_Bloque_F4_CertificatNePeutPasEtreSupprime() public {
        vm.prank(pirate);
        vm.expectRevert(CertiChainSecurise.CertificatImmuable.selector);
        attaquant.attaqueF4_supprimerCertificat("CERT-2026-001");

        // Même l'administrateur ne peut pas supprimer un certificat
        vm.prank(admin);
        vm.expectRevert(CertiChainSecurise.CertificatImmuable.selector);
        certichain.supprimerCertificat("CERT-2026-001");
    }

    function test_Bloque_F5_SeulEmetteurPeutRevoquer() public {
        // Un attaquant externe ne peut pas révoquer
        vm.prank(pirate);
        vm.expectRevert(
            abi.encodeWithSelector(
                CertiChainSecurise.NonEmetteurDuCertificat.selector,
                address(attaquant),
                universiteA
            )
        );
        attaquant.attaqueF5_revoquerCertificatAutrui("CERT-2026-001", "Sabotage");

        // Une AUTRE université pourtant accréditée ne peut pas non plus révoquer le certificat d'universiteA
        vm.prank(universiteB);
        vm.expectRevert(
            abi.encodeWithSelector(
                CertiChainSecurise.NonEmetteurDuCertificat.selector,
                universiteB,
                universiteA
            )
        );
        certichain.revoquerCertificat("CERT-2026-001", "Tentative croisee");
    }

    function test_Bloque_F6_IdentifiantsCertificatsUniques() public {
        // Même l'université légitime ne peut pas réutiliser un ID déjà émis
        vm.prank(universiteA);
        vm.expectRevert(
            abi.encodeWithSelector(
                CertiChainSecurise.CertificatDejaExistant.selector,
                "CERT-2026-001"
            )
        );
        certichain.emettreCertificat(
            "CERT-2026-001",
            "Doublon",
            "Autre Etudiant",
            pirate
        );

        // Et un attaquant est bloqué dès onlyAccredited
        vm.prank(pirate);
        vm.expectRevert(
            abi.encodeWithSelector(
                CertiChainSecurise.EtablissementNonAccredite.selector,
                address(attaquant)
            )
        );
        attaquant.attaqueF6_ecraserCertificatExistant("CERT-2026-001", "Faux", "Pirate", pirate);
    }

    function test_Bloque_F7_DesaccreditationNonAutoriseeRefusee() public {
        vm.prank(pirate);
        vm.expectRevert(
            abi.encodeWithSelector(
                CertiChainSecurise.NonAdministrateur.selector,
                address(attaquant)
            )
        );
        attaquant.attaqueF7_desaccrediterUniversite(universiteA);
    }

    function test_Bloque_F8_VolAdministrationRefuse() public {
        vm.prank(pirate);
        vm.expectRevert(
            abi.encodeWithSelector(
                CertiChainSecurise.NonAdministrateur.selector,
                address(attaquant)
            )
        );
        attaquant.attaqueF8_volerAdministration();

        assertEq(certichain.administrateur(), admin);
    }

    function test_Bloque_F9_CertificatInexistantRejete() public {
        vm.expectRevert(
            abi.encodeWithSelector(
                CertiChainSecurise.CertificatInexistant.selector,
                "ID-INEXISTANT-999"
            )
        );
        attaquant.attaqueF9_verifierCertificatInexistant("ID-INEXISTANT-999");

        assertFalse(certichain.certificatExiste("ID-INEXISTANT-999"));
    }

    function test_Bloque_F11_ValidationEntrees() public {
        // Adresse nulle pour un établissement
        vm.prank(admin);
        vm.expectRevert(CertiChainSecurise.AdresseNulleInterdite.selector);
        certichain.enregistrerEtablissement(address(0), "Test", "Tunis");

        // Établissement déjà enregistré
        vm.prank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(
                CertiChainSecurise.EtablissementDejaEnregistre.selector,
                universiteA
            )
        );
        certichain.enregistrerEtablissement(universiteA, "Doublon", "Tunis");

        // Chaîne vide lors de l'émission
        vm.prank(universiteA);
        vm.expectRevert(
            abi.encodeWithSelector(
                CertiChainSecurise.ChaineVideInterdite.selector,
                "idCertificat"
            )
        );
        certichain.emettreCertificat("", "Titre", "Nom", etudiant);

        // Adresse apprenant nulle
        vm.prank(universiteA);
        vm.expectRevert(CertiChainSecurise.AdresseNulleInterdite.selector);
        certichain.emettreCertificat("CERT-2026-999", "Titre", "Nom", address(0));
    }

    // =========================================================================
    // PARTIE 2 — FONCTIONNALITÉS LÉGITIMES (Non-régression)
    // =========================================================================

    function test_Legitime_VerificationEtConsultation() public view {
        (
            string memory intitule,
            string memory nomApprenant,
            address etab,
            uint256 dateEmission,
            bool estValide
        ) = certichain.verifierCertificat("CERT-2026-001");

        assertEq(intitule, "Ingenieur Cybersecurite");
        assertEq(nomApprenant, "Karim SELMI");
        assertEq(etab, universiteA);
        assertGt(dateEmission, 0);
        assertTrue(estValide);

        string[] memory certs = certichain.obtenirCertificatsApprenant(etudiant);
        assertEq(certs.length, 1);
        assertEq(certs[0], "CERT-2026-001");
    }

    function test_Legitime_RevocationParEmetteurEtDoubleRevocationBloquee() public {
        vm.prank(universiteA);
        certichain.revoquerCertificat("CERT-2026-001", "Erreur administrative de saisie");

        (, , , , bool estValide) = certichain.verifierCertificat("CERT-2026-001");
        assertFalse(estValide);

        // Une seconde révocation doit échouer pour préserver le motif initial
        vm.prank(universiteA);
        vm.expectRevert(
            abi.encodeWithSelector(
                CertiChainSecurise.CertificatDejaRevoque.selector,
                "CERT-2026-001"
            )
        );
        certichain.revoquerCertificat("CERT-2026-001", "Nouveau motif");
    }

    function test_Legitime_PaginationF12() public {
        vm.startPrank(universiteA);
        certichain.emettreCertificat("CERT-2026-002", "Cert 2", "Karim SELMI", etudiant);
        certichain.emettreCertificat("CERT-2026-003", "Cert 3", "Karim SELMI", etudiant);
        vm.stopPrank();

        string[] memory page1 = certichain.obtenirCertificatsApprenantPagine(etudiant, 0, 2);
        assertEq(page1.length, 2);
        assertEq(page1[0], "CERT-2026-001");
        assertEq(page1[1], "CERT-2026-002");

        string[] memory page2 = certichain.obtenirCertificatsApprenantPagine(etudiant, 2, 2);
        assertEq(page2.length, 1);
        assertEq(page2[0], "CERT-2026-003");
    }

    function test_Legitime_TransfertAdministrationDeuxEtapes() public {
        vm.prank(admin);
        certichain.transfererAdministration(nouvelAdmin);

        // Tant que le nouvel admin n'a pas accepté, l'ancien reste administrateur
        assertEq(certichain.administrateur(), admin);
        assertEq(certichain.administrateurEnAttente(), nouvelAdmin);

        // Un tiers ne peut pas accepter à la place du successeur
        vm.prank(pirate);
        vm.expectRevert(
            abi.encodeWithSelector(CertiChainSecurise.NonAdminEnAttente.selector, pirate)
        );
        certichain.accepterAdministration();

        // Le successeur accepte
        vm.prank(nouvelAdmin);
        certichain.accepterAdministration();

        assertEq(certichain.administrateur(), nouvelAdmin);
        assertEq(certichain.administrateurEnAttente(), address(0));
    }
}
