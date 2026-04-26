import 'app_localizations.dart';

class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override String get homeTitle => 'Inicio';
  @override String get greeting => 'Bienvenido';
  @override String get settings => 'Configuración';
  @override String get language => 'Idioma';
  @override String get measurementSystem => 'Sistema de medida';
  @override String get pressureUnit => 'Unidad de presión';
  @override String get update => 'Actualizar';
  @override String get cancel => 'Cancelar';
  @override String get addTyre => 'Agregar neumático';
  @override String get save => 'Guardar';

  // Screen labels
  @override String get vehicleId => 'ID del Vehículo';
  @override String get currentHours => 'Horas Actuales';
  @override String get currentKm => '{unit} Actual';
  @override String get trackingMethod => 'Método de Seguimiento';
  @override String get manufacturer => 'Fabricante';
  @override String get vehicleType => 'Tipo';
  @override String get model => 'Modelo';
  @override String get tyreSize => 'Tamaño del Neumático';
  @override String get removalTread => 'Banda de Rodadura de Retiro';
  @override String get vehicleComments => 'Comentarios del Vehículo';
  @override String get vehicleDiagram => 'Diagrama del Vehículo';
  @override String get recommendedPressure => 'Presión Recomendada';
  @override String get submit => 'Enviar';
  @override String get createVehicle => 'Crear Nuevo Vehículo';
  @override String get outsideTread => 'Profundidad de Banda Externa';
  @override String get insideTread => 'Profundidad de Banda Interna';
  @override String get averageTread => 'Banda Promedio';
  @override String get airPressure => 'Presión de Aire';
  @override String get lastRecordedDate => 'Última Fecha Registrada';
  @override String get lastRecordedHours => 'Últimas Horas Registradas';
  @override String get updateHours => 'Actualizar Horas';
  @override String get lastRecordedKm => 'Último {unit} Registrado';
  @override String get updateKm => 'Actualizar {unit}';
  @override String get vehicleNumber => 'Número de Vehículo';
  @override String get editVehicle => 'Editar Vehículo';

  @override String get selectedParentAccountLocation => 'Cuenta principal seleccionada y Ubicación';
  @override String get loadingMasterData => 'Cargando datos maestros...';
  @override String get creatingVehicle => 'Creando vehículo...';
  @override String get trackingMethodTitle => 'Método de Seguimiento';
  @override String get trackingMethodHours => 'Horas';
  @override String get trackingMethodDistance => 'Distancia';
  @override String get trackingMethodBoth => 'Ambos';
  @override String get searchHint => 'Buscar...';
  @override String get noDataAvailable => 'No hay datos disponibles';
  @override String get noTireInstalled => 'Sin\nNeumático\nInstalado';
  @override String get axleLabel => 'Eje';
  @override String get cancelRequestTitle => 'Cancelar Solicitud';
  @override String get cancelRequestMessage => '¿Está seguro de cancelar? Perderá los datos no guardados.';
  @override String get cancelRequestYes => 'Sí';
  @override String get currentDistance => 'Actual';
  @override String get enterCurrentDistance => 'Ingrese el actual';
  @override String get commentsHint => 'Los comentarios van aquí. (Máx. 200 caracteres)';
}