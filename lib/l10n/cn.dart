import 'app_localizations.dart';

class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([super.locale = 'zh']);

  @override String get homeTitle => '主页';
  @override String get greeting => '欢迎';
  @override String get settings => '设置';
  @override String get language => '语言';
  @override String get measurementSystem => '测量系统';
  @override String get pressureUnit => '压力单位';
  @override String get update => '更新';
  @override String get cancel => '取消';
  @override String get addTyre => '添加轮胎';
  @override String get save => '保存';

  // Screen labels
  @override String get vehicleId => '车辆编号';
  @override String get currentHours => '当前小时数';
  @override String get currentKm => '当前{unit}';
  @override String get trackingMethod => '追踪方式';
  @override String get manufacturer => '制造商';
  @override String get vehicleType => '类型';
  @override String get model => '型号';
  @override String get tyreSize => '轮胎尺寸';
  @override String get removalTread => '更换胎纹深度';
  @override String get vehicleComments => '车辆备注';
  @override String get vehicleDiagram => '车辆图示';
  @override String get recommendedPressure => '建议气压';
  @override String get submit => '提交';
  @override String get createVehicle => '新建车辆';
  @override String get outsideTread => '外侧胎纹深度';
  @override String get insideTread => '内侧胎纹深度';
  @override String get averageTread => '平均胎纹';
  @override String get airPressure => '气压';
  @override String get lastRecordedDate => '最近记录日期';
  @override String get lastRecordedHours => '最近记录小时数';
  @override String get updateHours => '更新小时数';
  @override String get lastRecordedKm => '最近记录{unit}';
  @override String get updateKm => '更新{unit}';
  @override String get vehicleNumber => '车辆号码';
  @override String get editVehicle => '编辑车辆';

  @override String get selectedParentAccountLocation => '已选父账户和位置';
  @override String get loadingMasterData => '正在加载主数据...';
  @override String get creatingVehicle => '正在创建车辆...';
  @override String get trackingMethodTitle => '追踪方式';
  @override String get trackingMethodHours => '小时';
  @override String get trackingMethodDistance => '距离';
  @override String get trackingMethodBoth => '两者';
  @override String get searchHint => '搜索...';
  @override String get noDataAvailable => '无可用数据';
  @override String get noTireInstalled => '未\n安装\n轮胎';
  @override String get axleLabel => '车轴';
  @override String get cancelRequestTitle => '取消请求';
  @override String get cancelRequestMessage => '您确定要取消吗？未保存的数据将会丢失。';
  @override String get cancelRequestYes => '是';
  @override String get currentDistance => '当前';
  @override String get enterCurrentDistance => '输入当前值';
  @override String get commentsHint => '请在此输入备注。（最多200个字符）';
}