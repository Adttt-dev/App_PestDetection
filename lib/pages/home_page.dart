import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import '../models/pest_detection.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
// import '../widgets/detection_card.dart';
import '../widgets/stat_card.dart';
import '../widgets/dialogs.dart';
import '../widgets/bottom_sheets.dart';
import '../widgets/alert_overlay.dart';

class HomePage extends StatefulWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  late ApiService _apiService;
  final NotificationService _notificationService = NotificationService();
  
  bool motionDetected = false;
  int totalDetections = 0;
  String lastDetectionTime = "-";
  bool systemActive = true;
  
  Timer? _timer;
  bool isLoading = true;
  String connectionStatus = "Menghubungkan...";
  
  List<PestDetection> detectionHistory = [];
  Set<int> processedIds = {};
  Map<int, Uint8List> imageCache = {};
  
  late AnimationController _pulseController;
  late AnimationController _rotateController;
  late AnimationController _alertController;
  late AnimationController _notificationController;

  @override
  void initState() {
    super.initState();
    _apiService = ApiService("http://10.49.53.89:5000"); // GANTI IP INI!
    _notificationService.initialize(); // Initialize notifications
    _initAnimationControllers();
    _startMonitoring();
  }

  void _initAnimationControllers() {
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    
    _rotateController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    )..repeat();
    
    _alertController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    )..repeat(reverse: true);
    
    _notificationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
  }

  void _startMonitoring() {
    loadHistory();
    _timer = Timer.periodic(const Duration(seconds: 2), (timer) {
      checkNewDetection();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseController.dispose();
    _rotateController.dispose();
    _alertController.dispose();
    _notificationController.dispose();
    super.dispose();
  }

  Future<void> loadHistory() async {
    try {
      final detections = await _apiService.getHistory(limit: 50);
      
      if (!mounted) return;
      
      setState(() {
        detectionHistory = detections;
        processedIds = detectionHistory.map((d) => d.id).toSet();
        isLoading = false;
        connectionStatus = "Terhubung";
      });
      
      _loadImagesToCache();
      print("✅ Loaded ${detectionHistory.length} history items");
    } catch (e) {
      debugPrint('❌ Error loadHistory: $e');
      if (!mounted) return;
      setState(() {
        isLoading = false;
        connectionStatus = "Error loading history";
      });
    }
  }

  void _loadImagesToCache() {
    for (var detection in detectionHistory) {
      if (detection.imageBase64.isNotEmpty && !imageCache.containsKey(detection.id)) {
        try {
          imageCache[detection.id] = base64Decode(detection.imageBase64);
        } catch (e) {
          debugPrint('❌ Error caching image ${detection.id}: $e');
        }
      }
    }
  }

  Future<void> checkNewDetection() async {
    try {
      final data = await _apiService.getCurrentData();
      
      if (!mounted) return;
      
      setState(() {
        motionDetected = data['motion'] ?? false;
        totalDetections = data['totalDetections'] ?? 0;
        lastDetectionTime = data['lastDetection'] ?? "-";
        systemActive = data['systemActive'] ?? true;
        connectionStatus = "Terhubung";
      });
      
      if (data['newDetection'] == true && data['id'] != null) {
        int newId = data['id'];
        if (!processedIds.contains(newId)) {
          print("🆕 New detection ID: $newId");
          _addNewDetection(data);
        }
      }
    } on TimeoutException catch (_) {
      if (!mounted) return;
      setState(() => connectionStatus = "Timeout");
    } catch (e) {
      if (e.toString().contains('ClientException')) {
        if (!mounted) return;
        setState(() => connectionStatus = "Tidak Terhubung");
      }
      debugPrint('❌ Error checkNewDetection: $e');
    }
  }

  void _addNewDetection(Map<String, dynamic> data) {
    try {
      final detection = PestDetection(
        id: data['id'] ?? 0,
        timestamp: data['timestamp']?.toString() ?? DateTime.now().toString(),
        imageBase64: data['image']?.toString() ?? '',
        motionDetected: true,
        confidence: data['confidence'] ?? 0,
        pestName: data['pestName']?.toString() ?? data['pest_name']?.toString() ?? 'Unknown Pest',
      );
      
      if (processedIds.contains(detection.id)) return;
      if (!mounted) return;
      
      setState(() {
        detectionHistory.insert(0, detection);
        processedIds.add(detection.id);
        
        if (detection.imageBase64.isNotEmpty) {
          try {
            imageCache[detection.id] = base64Decode(detection.imageBase64);
          } catch (e) {
            debugPrint('❌ Error caching new image: $e');
          }
        }
        
        if (detectionHistory.length > 50) {
          final removed = detectionHistory.removeLast();
          processedIds.remove(removed.id);
          imageCache.remove(removed.id);
        }
      });
      
      print("✅ Added new detection: ID=${detection.id}");
      
      // 🔔 KIRIM NOTIFIKASI REAL-TIME
      _notificationService.showPestDetectionNotification(
        pestName: detection.pestName,
        confidence: detection.confidence,
        detectionId: detection.id,
      );
      
      // Tampilkan alert overlay di dalam app
      AlertOverlay.showPestAlert(
        context,
        detection,
        imageCache[detection.id],
        _notificationController,
        () => BottomSheets.showDetectionHistory(
          context,
          detectionHistory,
          imageCache,
          (det) => Dialogs.showDetailImage(context, det, imageCache[det.id]),
        ),
      );
    } catch (e) {
      debugPrint('❌ Error _addNewDetection: $e');
    }
  }

  Future<void> sendCommand(String command, dynamic value) async {
    try {
      final success = await _apiService.sendCommand(command, value);
      if (success) {
        checkNewDetection();
      } else {
        _showErrorSnackBar('Gagal mengirim perintah');
      }
    } catch (e) {
      debugPrint('❌ Error sendCommand: $e');
      _showErrorSnackBar('Gagal mengirim perintah');
    }
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red[700],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _showSuccessSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.green[700],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF1B5E20),
              Color(0xFF2E7D32),
              Color(0xFF43A047),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: isLoading
                    ? _buildLoadingState()
                    : RefreshIndicator(
                        onRefresh: loadHistory,
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            _buildStatusCard(),
                            const SizedBox(height: 20),
                            _buildStatsCards(),
                            const SizedBox(height: 20),
                            _buildDetectedPestImages(),
                            const SizedBox(height: 20),
                            _buildGalleryCard(),
                            const SizedBox(height: 80),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Dialogs.showIpDialog(
          context,
          _apiService.apiUrl,
          (newUrl) {
            _apiService.updateApiUrl(newUrl);
            loadHistory();
          },
          _showErrorSnackBar,
          _showSuccessSnackBar,
        ),
        icon: const Icon(Icons.settings_input_antenna),
        label: const Text('Pengaturan'),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF2E7D32),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          RotationTransition(
            turns: _rotateController,
            child: const Icon(
              Icons.pest_control,
              size: 60,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Memuat data...',
            style: TextStyle(color: Colors.white, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '🐛 Smart Farming',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Pest Detection System',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _buildConnectionBadge(),
        ],
      ),
    );
  }

  Widget _buildConnectionBadge() {
    final isConnected = connectionStatus == "Terhubung";
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isConnected ? Colors.green[400] : Colors.red[400],
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: (isConnected ? Colors.green : Colors.red).withOpacity(0.3),
            blurRadius: 8,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: _pulseController,
            child: Icon(
              isConnected ? Icons.wifi : Icons.wifi_off,
              size: 14,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            connectionStatus,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: systemActive 
              ? [Colors.green[400]!, Colors.green[600]!]
              : [Colors.grey[400]!, Colors.grey[600]!],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: (systemActive ? Colors.green : Colors.grey).withOpacity(0.4),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            setState(() => systemActive = !systemActive);
            sendCommand('systemActive', systemActive);
          },
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    systemActive ? Icons.visibility : Icons.visibility_off,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    systemActive 
                        ? 'Memantau aktivitas hama'
                        : 'Monitoring dinonaktifkan',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                    ),
                  ),
                ),
                Switch(
                  value: systemActive,
                  onChanged: (val) {
                    setState(() => systemActive = val);
                    sendCommand('systemActive', val);
                  },
                  activeColor: Colors.white,
                  activeTrackColor: Colors.white.withOpacity(0.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatsCards() {
    return Row(
      children: [
        Expanded(
          child: StatCard(
            title: 'Total Deteksi',
            value: detectionHistory.length.toString(),
            icon: Icons.bug_report,
            gradient: [Colors.red[400]!, Colors.red[600]!],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: StatCard(
            title: 'Status',
            value: motionDetected ? 'Aktif' : 'Aman',
            icon: motionDetected ? Icons.warning : Icons.check_circle,
            gradient: motionDetected 
                ? [Colors.orange[400]!, Colors.orange[600]!]
                : [Colors.green[400]!, Colors.green[600]!],
          ),
        ),
      ],
    );
  }

  Widget _buildDetectedPestImages() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red[100],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.bug_report, color: Colors.red[700]),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Gambar Hama Terdeteksi',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            detectionHistory.isEmpty
                ? _buildEmptyDetections()
                : _buildDetectionList(),
            if (lastDetectionTime != "-") _buildLastDetectionTime(),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyDetections() {
    return Container(
      width: double.infinity,
      height: 200,
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.bug_report_outlined, size: 48, color: Colors.grey[400]),
          const SizedBox(height: 8),
          Text(
            'Belum ada hama terdeteksi',
            style: TextStyle(color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Widget _buildDetectionList() {
    return Column(
      children: [
        SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: detectionHistory.take(5).length,
            itemBuilder: (context, index) {
              final detection = detectionHistory[index];
              return _buildDetectionThumbnail(detection);
            },
          ),
        ),
        if (detectionHistory.length > 5) ...[
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => BottomSheets.showGallery(
              context,
              detectionHistory,
              imageCache,
              (det) => Dialogs.showDetailImage(context, det, imageCache[det.id]),
            ),
            icon: const Icon(Icons.photo_library),
            label: Text('Lihat Semua (${detectionHistory.length})'),
            style: TextButton.styleFrom(foregroundColor: Colors.red[700]),
          ),
        ],
      ],
    );
  }

  Widget _buildDetectionThumbnail(PestDetection detection) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: GestureDetector(
        onTap: () => Dialogs.showDetailImage(context, detection, imageCache[detection.id]),
        child: Container(
          width: 160,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                    child: imageCache.containsKey(detection.id)
                        ? Image.memory(imageCache[detection.id]!, fit: BoxFit.cover)
                        : Icon(Icons.image_outlined, size: 40, color: Colors.grey[400]),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.red[400]!, Colors.red[600]!],
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.bug_report, size: 12, color: Colors.white),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              detection.pestName,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.access_time, size: 12, color: Colors.grey[600]),
                            const SizedBox(width: 4),
                            Text(
                              detection.timestamp.split(' ').length > 1
                                  ? detection.timestamp.split(' ').last.substring(0, 5)
                                  : '-',
                              style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                            ),
                          ],
                        ),
                        Text(
                          '#${detection.id}',
                          style: TextStyle(fontSize: 10, color: Colors.grey[500]),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.orange[300]!, Colors.orange[500]!],
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${detection.confidence}%',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLastDetectionTime() {
    return Column(
      children: [
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.orange[50],
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.orange[200]!),
          ),
          child: Row(
            children: [
              Icon(Icons.access_time, size: 16, color: Colors.orange[700]),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Deteksi terakhir: $lastDetectionTime',
                  style: TextStyle(fontSize: 12, color: Colors.orange[900]),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGalleryCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => BottomSheets.showGallery(
            context,
            detectionHistory,
            imageCache,
            (det) => Dialogs.showDetailImage(context, det, imageCache[det.id]),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.purple[400]!, Colors.purple[600]!],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.photo_library, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Galeri Deteksi',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      Text(
                        '${detectionHistory.length} gambar tersimpan',
                        style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: Colors.grey[400]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}   