import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const IoTApp());
}

class IoTApp extends StatelessWidget {
  const IoTApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'IoT Dashboard Firebase',
      theme: ThemeData(
        primarySwatch: Colors.teal,
        useMaterial3: true,
      ),
      home: const MainPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int _selectedIndex = 0;

  bool autoMode = false;
  bool fanOn = false;
  bool mistOn = false;
  bool _dialogOpen = false;

  double temperature = 25;
  double humidity = 50;
  double light = 300;
  double airQuality = 30;

  late DatabaseReference _dbRef;

  @override
  void initState() {
    super.initState();
    _dbRef = FirebaseDatabase.instance.ref();

    // Lắng nghe dữ liệu realtime từ Firebase
    _dbRef.child('iotData').onValue.listen((event) {
      final data = event.snapshot.value as Map<dynamic, dynamic>?;
      if (data == null) return;
      setState(() {
        temperature = (data['temperature'] ?? 25).toDouble();
        humidity = (data['humidity'] ?? 50).toDouble();
        light = (data['light'] ?? 300).toDouble();
        airQuality = (data['airQuality'] ?? 30).toDouble();
        autoMode = (data['autoMode'] ?? false);
        fanOn = (data['fanOn'] ?? false);
        mistOn = (data['mistOn'] ?? false);
      });

      if (autoMode) {
        _autoControlLogic();
      }
      _checkAlerts();
    });
  }

  Future<void> _updateFirebase(String key, dynamic value) async {
    await _dbRef.child('iotData').update({key: value});
  }

  // 🔥 Logic tự động điều khiển
  void _autoControlLogic() async {
    bool newFan = fanOn;
    bool newMist = mistOn;

    if (temperature > 35) {
      newFan = true;
    } else if (temperature < 30) {
      newFan = false;
    }

    if (humidity < 30) {
      newMist = true;
    } else if (humidity > 45) {
      newMist = false;
    }

    // Chỉ update Firebase nếu có thay đổi
    if (newFan != fanOn) {
      fanOn = newFan;
      await _updateFirebase('fanOn', fanOn);
    }
    if (newMist != mistOn) {
      mistOn = newMist;
      await _updateFirebase('mistOn', mistOn);
    }

    setState(() {});
  }

  void _checkAlerts() {
    if (temperature > 35) {
      _showAlertIfNeeded('Nhiệt độ quá cao',
          'Nhiệt độ đang ${temperature.toStringAsFixed(1)}°C. Cần hạ nhiệt!');
    }
    if (humidity < 25) {
      _showAlertIfNeeded('Độ ẩm quá thấp',
          'Độ ẩm chỉ ${humidity.toStringAsFixed(0)}%. Cần phun ẩm!');
    }
  }

  void _showAlertIfNeeded(String title, String message) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    _dialogOpen = false;
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_buildHome(), _buildControl(), _buildAbout()];
    return Scaffold(
      appBar: AppBar(title: const Text('IoT Dashboard Firebase')),
      body: pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Trang chủ'),
          BottomNavigationBarItem(icon: Icon(Icons.toggle_on_outlined), label: 'Điều khiển'),
          BottomNavigationBarItem(icon: Icon(Icons.info_outline), label: 'Thông tin'),
        ],
      ),
    );
  }

  // 🌡 Trang chủ
  Widget _buildHome() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          GridView.count(
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            crossAxisCount: MediaQuery.of(context).size.width > 600 ? 2 : 1,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 3.2,
            children: [
              SensorCard(
                icon: Icons.thermostat_outlined,
                label: 'Nhiệt độ',
                value: '${temperature.toStringAsFixed(1)} °C',
                progress: (temperature - 10) / 40,
                color: _colorForTemperature(temperature),
                statusText: _statusForTemperature(temperature),
              ),
              SensorCard(
                icon: Icons.water_drop_outlined,
                label: 'Độ ẩm',
                value: '${humidity.toStringAsFixed(0)} %',
                progress: humidity / 100,
                color: _colorForHumidity(humidity),
                statusText: _statusForHumidity(humidity),
              ),
              SensorCard(
                icon: Icons.wb_sunny_outlined,
                label: 'Ánh sáng',
                value: '${light.toStringAsFixed(0)} lx',
                progress: (light.clamp(0, 1000) / 1000),
                color: _colorForLight(light),
                statusText: _statusForLight(light),
              ),
              SensorCard(
                icon: Icons.air_outlined,
                label: 'Chất lượng không khí',
                value: airQuality.toStringAsFixed(0),
                progress: (airQuality.clamp(0, 300) / 300),
                color: _colorForAirQuality(airQuality),
                statusText: _statusForAirQuality(airQuality),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 🔘 Trang điều khiển
  Widget _buildControl() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Chế độ Tự động (Auto Mode)'),
                    subtitle: const Text('Nếu bật, app sẽ tự bật/tắt thiết bị theo cảm biến'),
                    value: autoMode,
                    onChanged: (v) async {
                      setState(() => autoMode = v);
                      await _updateFirebase('autoMode', v);
                      if (v) _autoControlLogic();
                    },
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.toys),
                    title: const Text('Quạt (Relay 1)'),
                    trailing: Switch(
                      value: fanOn,
                      onChanged: autoMode
                          ? null
                          : (v) async {
                              setState(() => fanOn = v);
                              await _updateFirebase('fanOn', v);
                            },
                    ),
                    subtitle: autoMode ? const Text('Đang bị khóa do Auto Mode') : null,
                  ),
                  ListTile(
                    leading: const Icon(Icons.cloud),
                    title: const Text('Phun sương (Relay 2)'),
                    trailing: Switch(
                      value: mistOn,
                      onChanged: autoMode
                          ? null
                          : (v) async {
                              setState(() => mistOn = v);
                              await _updateFirebase('mistOn', v);
                            },
                    ),
                    subtitle: autoMode ? const Text('Đang bị khóa do Auto Mode') : null,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAbout() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text('Thông tin App', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          SizedBox(height: 12),
          Text(
            'Ứng dụng IoT Flutter kết nối Firebase Realtime Database.\n\n'
            '- Trang chủ hiển thị cảm biến realtime\n'
            '- Trang điều khiển bật/tắt relay\n'
            '- Auto mode tự động điều khiển thiết bị theo ngưỡng\n'
            '- Cảnh báo khi vượt giới hạn\n',
          ),
        ],
      ),
    );
  }

  // === Helper Functions ===
  Color _colorForTemperature(double t) {
    if (t >= 35) return Colors.redAccent;
    if (t >= 30) return Colors.orangeAccent;
    return Colors.green;
  }

  String _statusForTemperature(double t) {
    if (t >= 35) return 'Nguy hiểm';
    if (t >= 30) return 'Nóng';
    return 'Bình thường';
  }

  Color _colorForHumidity(double h) {
    if (h <= 25) return Colors.redAccent;
    if (h <= 40) return Colors.orangeAccent;
    return Colors.green;
  }

  String _statusForHumidity(double h) {
    if (h <= 25) return 'Quá thấp';
    if (h <= 40) return 'Thấp';
    return 'Ổn';
  }

  Color _colorForAirQuality(double a) {
    if (a >= 200) return Colors.redAccent;
    if (a >= 100) return Colors.orangeAccent;
    return Colors.green;
  }

  String _statusForAirQuality(double a) {
    if (a >= 200) return 'Rất xấu';
    if (a >= 100) return 'Xấu';
    return 'Tốt';
  }

  Color _colorForLight(double l) {
    if (l >= 800) return Colors.yellow.shade800;
    if (l >= 200) return Colors.green;
    return Colors.blueGrey;
  }

  String _statusForLight(double l) {
    if (l >= 800) return 'Sáng rất nhiều';
    if (l >= 200) return 'Sáng';
    return 'Tối';
  }
}

class SensorCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final double progress;
  final Color color;
  final String statusText;

  const SensorCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.progress,
    required this.color,
    required this.statusText,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              // ignore: deprecated_member_use
              backgroundColor: color.withOpacity(0.15),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      Padding(
                        padding: const EdgeInsets.only(left: 8.0),
                        child: Text(statusText, style: TextStyle(color: color)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8.0),
                    child: LinearProgressIndicator(
                      value: progress.clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: Colors.black12,
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                    ),
                  ),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}
