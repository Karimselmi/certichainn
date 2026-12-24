// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

contract CertiChain {
    // Structure d'un établissement
    struct Etablissement {
        string nom;
        string adresse;
        bool estAccredite;
    }

    // Structure d'un certificat
    struct Certificat {
        string intitule;
        string nomApprenant;
        address adresseApprenant;
        uint dateEmission;
        string etablissementNom;
        address etablissementAdresse;
        bool estRevoque;
        string motifRevocation;
    }

    // Propriétés du contrat
    address public administrateur;
    mapping(address => Etablissement) public etablissements;
    mapping(string => Certificat) public certificats;
    string[] public listeCertificats;

    // Événements
    event EtablissementEnregistre(address compte, string nom);
    event CertificatEmis(string idCertificat, string intitule, address apprenant);
    event CertificatRevoque(string idCertificat, string motif);

    constructor() {
        administrateur = msg.sender;
    }

    // ==============================================
    // GESTION DES ÉTABLISSEMENTS
    // ==============================================
    function enregistrerEtablissement(
        address compte,
        string memory nom,
        string memory adresse
    ) public {
        etablissements[compte] = Etablissement({
            nom: nom,
            adresse: adresse,
            estAccredite: true
        });
        emit EtablissementEnregistre(compte, nom);
    }

    function modifierAccreditation(address compte, bool statut) public {
        etablissements[compte].estAccredite = statut;
    }

    // ==============================================
    // ÉMISSION ET GESTION DES CERTIFICATS
    // ==============================================
    function emettreCertificat(
        string memory idCertificat,
        string memory intitule,
        string memory nomApprenant,
        address adresseApprenant
    ) public {
        certificats[idCertificat] = Certificat({
            intitule: intitule,
            nomApprenant: nomApprenant,
            adresseApprenant: adresseApprenant,
            dateEmission: block.timestamp,
            etablissementNom: etablissements[msg.sender].nom,
            etablissementAdresse: msg.sender,
            estRevoque: false,
            motifRevocation: ""
        });
        listeCertificats.push(idCertificat);
        emit CertificatEmis(idCertificat, intitule, adresseApprenant);
    }

    function modifierCertificat(
        string memory idCertificat,
        string memory nouveauIntitule
    ) public {
        certificats[idCertificat].intitule = nouveauIntitule;
    }

    function revoquerCertificat(
        string memory idCertificat,
        string memory motif
    ) public {
        certificats[idCertificat].estRevoque = true;
        certificats[idCertificat].motifRevocation = motif;
        emit CertificatRevoque(idCertificat, motif);
    }

    function supprimerCertificat(string memory idCertificat) public {
        delete certificats[idCertificat];
    }

    // ==============================================
    // CONSULTATION ET VÉRIFICATION
    // ==============================================
    function verifierCertificat(string memory idCertificat) public view returns (
        string memory intitule,
        string memory nomApprenant,
        address etablissement,
        uint dateEmission,
        bool estValide
    ) {
        Certificat storage c = certificats[idCertificat];
        return (
            c.intitule,
            c.nomApprenant,
            c.etablissementAdresse,
            c.dateEmission,
            !c.estRevoque
        );
    }

    function obtenirCertificatsApprenant(address apprenant) public view returns (string[] memory) {
        uint compteur = 0;
        for (uint i = 0; i < listeCertificats.length; i++) {
            if (certificats[listeCertificats[i]].adresseApprenant == apprenant) {
                compteur++;
            }
        }
        string[] memory resultat = new string[](compteur);
        uint index = 0;
        for (uint i = 0; i < listeCertificats.length; i++) {
            if (certificats[listeCertificats[i]].adresseApprenant == apprenant) {
                resultat[index] = listeCertificats[i];
                index++;
            }
        }
        return resultat;
    }

    // ==============================================
    // GESTION ADMINISTRATEUR
    // ==============================================
    function transfererAdministration(address nouveauAdmin) public {
        administrateur = nouveauAdmin;
    }
}
