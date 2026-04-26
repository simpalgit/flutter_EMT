import 'app_localizations.dart';

class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([super.locale = 'pt']);

  @override String get homeTitle => 'Início';
  @override String get greeting => 'Bem-vindo';
  @override String get settings => 'Configurações';
  @override String get language => 'Idioma';
  @override String get measurementSystem => 'Sistema de medição';
  @override String get pressureUnit => 'Unidade de pressão';
  @override String get update => 'Atualizar';
  @override String get cancel => 'Cancelar';
  @override String get addTyre => 'Adicionar pneu';
  @override String get save => 'Salvar';

  // Screen labels
  @override String get vehicleId => 'ID do Veículo';
  @override String get currentHours => 'Horas Atuais';
  @override String get currentKm => '{unit} Atual';
  @override String get trackingMethod => 'Método de Rastreamento';
  @override String get manufacturer => 'Fabricante';
  @override String get vehicleType => 'Tipo';
  @override String get model => 'Modelo';
  @override String get tyreSize => 'Tamanho do Pneu';
  @override String get removalTread => 'Banda de Rodagem de Remoção';
  @override String get vehicleComments => 'Comentários do Veículo';
  @override String get vehicleDiagram => 'Diagrama do Veículo';
  @override String get recommendedPressure => 'Pressão Recomendada';
  @override String get submit => 'Enviar';
  @override String get createVehicle => 'Criar Novo Veículo';
  @override String get outsideTread => 'Profundidade Banda Externa';
  @override String get insideTread => 'Profundidade Banda Interna';
  @override String get averageTread => 'Banda Média';
  @override String get airPressure => 'Pressão do Ar';
  @override String get lastRecordedDate => 'Última Data Registrada';
  @override String get lastRecordedHours => 'Últimas Horas Registradas';
  @override String get updateHours => 'Atualizar Horas';
  @override String get lastRecordedKm => 'Último {unit} Registrado';
  @override String get updateKm => 'Atualizar {unit}';
  @override String get vehicleNumber => 'Número do Veículo';
  @override String get editVehicle => 'Editar Veículo';

  @override String get selectedParentAccountLocation => 'Conta principal selecionada & Localização';
  @override String get loadingMasterData => 'Carregando dados principais...';
  @override String get creatingVehicle => 'Criando veículo...';
  @override String get trackingMethodTitle => 'Método de Rastreamento';
  @override String get trackingMethodHours => 'Horas';
  @override String get trackingMethodDistance => 'Distância';
  @override String get trackingMethodBoth => 'Ambos';
  @override String get searchHint => 'Pesquisar...';
  @override String get noDataAvailable => 'Nenhum dado disponível';
  @override String get noTireInstalled => 'Sem\nPneu\nInstalado';
  @override String get axleLabel => 'Eixo';
  @override String get cancelRequestTitle => 'Cancelar Solicitação';
  @override String get cancelRequestMessage => 'Tem certeza que deseja cancelar? Os dados não salvos serão perdidos.';
  @override String get cancelRequestYes => 'Sim';
  @override String get currentDistance => 'Atual';
  @override String get enterCurrentDistance => 'Inserir valor atual';
  @override String get commentsHint => 'Os comentários vão aqui. (Máx. 200 caracteres)';
}