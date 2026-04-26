import 'app_localizations.dart';

class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get homeTitle => 'Startseite';

  @override
  String get greeting => 'Willkommen';

  @override
  String get settings => 'Einstellungen';

  @override
  String get language => 'Sprache';

  @override
  String get measurementSystem => 'Maßsystem';

  @override
  String get pressureUnit => 'Druckeinheit';

  @override
  String get update => 'Aktualisieren';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get addTyre => 'Reifen hinzufügen';

  @override
  String get save => 'Speichern';

  // Screen labels
  @override String get vehicleId => 'Fahrzeug-ID';
  @override String get currentHours => 'Aktuelle Stunden';
  @override String get currentKm => 'Aktuelle {unit}';
  @override String get trackingMethod => 'Verfolgungsmethode';
  @override String get manufacturer => 'Hersteller';
  @override String get vehicleType => 'Typ';
  @override String get model => 'Modell';
  @override String get tyreSize => 'Reifengröße';
  @override String get removalTread => 'Abnahme-Profiltiefe';
  @override String get vehicleComments => 'Fahrzeugkommentare';
  @override String get vehicleDiagram => 'Fahrzeugdiagramm';
  @override String get recommendedPressure => 'Empfohlener Druck';
  @override String get submit => 'Einreichen';
  @override String get createVehicle => 'Neues Fahrzeug erstellen';
  @override String get outsideTread => 'Außenprofiltiefe';
  @override String get insideTread => 'Innenprofiltiefe';
  @override String get averageTread => 'Durchschnittsprofil';
  @override String get airPressure => 'Luftdruck';
  @override String get lastRecordedDate => 'Zuletzt erfasstes Datum';
  @override String get lastRecordedHours => 'Zuletzt erfasste Stunden';
  @override String get updateHours => 'Stunden aktualisieren';
  @override String get lastRecordedKm => 'Zuletzt erfasste {unit}';
  @override String get updateKm => '{unit} aktualisieren';
  @override String get vehicleNumber => 'Fahrzeugnummer';
  @override String get editVehicle => 'Fahrzeug bearbeiten';
}