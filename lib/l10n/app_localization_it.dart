import 'app_localizations.dart';

class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([super.locale = 'it']);

  @override String get homeTitle => 'Home';
  @override String get greeting => 'Benvenuto';
  @override String get settings => 'Impostazioni';
  @override String get language => 'Lingua';
  @override String get measurementSystem => 'Sistema di misura';
  @override String get pressureUnit => 'Unità di pressione';
  @override String get update => 'Aggiorna';
  @override String get cancel => 'Annulla';
  @override String get addTyre => 'Aggiungi pneumatico';
  @override String get save => 'Salva';

  // Screen labels
  @override String get vehicleId => 'ID Veicolo';
  @override String get currentHours => 'Ore Attuali';
  @override String get currentKm => '{unit} Attuale';
  @override String get trackingMethod => 'Metodo di Tracciamento';
  @override String get manufacturer => 'Produttore';
  @override String get vehicleType => 'Tipo';
  @override String get model => 'Modello';
  @override String get tyreSize => 'Dimensione Pneumatico';
  @override String get removalTread => 'Battistrada di Rimozione';
  @override String get vehicleComments => 'Commenti Veicolo';
  @override String get vehicleDiagram => 'Diagramma Veicolo';
  @override String get recommendedPressure => 'Pressione Consigliata';
  @override String get submit => 'Invia';
  @override String get createVehicle => 'Crea Nuovo Veicolo';
  @override String get outsideTread => 'Profondità Battistrada Esterno';
  @override String get insideTread => 'Profondità Battistrada Interno';
  @override String get averageTread => 'Battistrada Medio';
  @override String get airPressure => 'Pressione Aria';
  @override String get lastRecordedDate => 'Ultima Data Registrata';
  @override String get lastRecordedHours => 'Ultime Ore Registrate';
  @override String get updateHours => 'Aggiorna Ore';
  @override String get lastRecordedKm => 'Ultima {unit} Registrata';
  @override String get updateKm => 'Aggiorna {unit}';
  @override String get vehicleNumber => 'Numero Veicolo';
  @override String get editVehicle => 'Modifica Veicolo';
}