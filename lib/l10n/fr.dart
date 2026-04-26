import 'app_localizations.dart';

class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([super.locale = 'fr']);

  @override
  String get homeTitle => 'Accueil';

  @override
  String get greeting => 'Bienvenue';

  @override
  String get settings => 'Paramètres';

  @override
  String get language => 'Langue';

  @override
  String get measurementSystem => 'Système de mesure';

  @override
  String get pressureUnit => 'Unité de pression';

  @override
  String get update => 'Mettre à jour';

  @override
  String get cancel => 'Annuler';

  @override
  String get addTyre => 'Ajouter un pneu';

  @override
  String get save => 'Enregistrer';

  // Screen labels
  @override String get vehicleId => 'ID Véhicule';
  @override String get currentHours => 'Heures Actuelles';
  @override String get currentKm => '{unit} Actuel';
  @override String get trackingMethod => 'Méthode de Suivi';
  @override String get manufacturer => 'Fabricant';
  @override String get vehicleType => 'Type';
  @override String get model => 'Modèle';
  @override String get tyreSize => 'Taille du Pneu';
  @override String get removalTread => 'Profondeur de Dépose';
  @override String get vehicleComments => 'Commentaires Véhicule';
  @override String get vehicleDiagram => 'Schéma du Véhicule';
  @override String get recommendedPressure => 'Pression Recommandée';
  @override String get submit => 'Soumettre';
  @override String get createVehicle => 'Créer un Nouveau Véhicule';
  @override String get outsideTread => 'Profondeur Externe';
  @override String get insideTread => 'Profondeur Interne';
  @override String get averageTread => 'Profondeur Moyenne';
  @override String get airPressure => "Pression d'Air";
  @override String get lastRecordedDate => 'Dernière Date Enregistrée';
  @override String get lastRecordedHours => 'Dernières Heures Enregistrées';
  @override String get updateHours => 'Mettre à Jour les Heures';
  @override String get lastRecordedKm => 'Dernière {unit} Enregistrée';
  @override String get updateKm => 'Mettre à Jour {unit}';
  @override String get vehicleNumber => 'Numéro de Véhicule';
  @override String get editVehicle => 'Modifier le Véhicule';

  @override String get selectedParentAccountLocation => 'Compte principal sélectionné & Emplacement';
  @override String get loadingMasterData => 'Chargement des données de base...';
  @override String get creatingVehicle => 'Création du véhicule...';
  @override String get trackingMethodTitle => 'Méthode de Suivi';
  @override String get trackingMethodHours => 'Heures';
  @override String get trackingMethodDistance => 'Distance';
  @override String get trackingMethodBoth => 'Les deux';
  @override String get searchHint => 'Rechercher...';
  @override String get noDataAvailable => 'Aucune donnée disponible';
  @override String get noTireInstalled => 'Aucun\nPneu\nInstallé';
  @override String get axleLabel => 'Essieu';
  @override String get cancelRequestTitle => 'Annuler la Demande';
  @override String get cancelRequestMessage => 'Êtes-vous sûr de vouloir annuler ? Les données non enregistrées seront perdues.';
  @override String get cancelRequestYes => 'Oui';
  @override String get currentDistance => 'Actuel';
  @override String get enterCurrentDistance => 'Entrer la valeur actuelle';
  @override String get commentsHint => 'Les commentaires vont ici. (Max. 200 caractères)';
}