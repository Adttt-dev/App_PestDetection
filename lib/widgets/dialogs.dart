import 'package:flutter/material.dart';
import 'dart:typed_data';
import '../models/pest_detection.dart';

class Dialogs {
  static void showDetailImage(
    BuildContext context,
    PestDetection detection,
    Uint8List? cachedImage,
  ) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(25),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailHeader(context, detection),
              if (cachedImage != null) _buildDetailImage(cachedImage),
              _buildDetailInfo(detection),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _buildDetailHeader(BuildContext context, PestDetection detection) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.green[600]!, Colors.green[800]!],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.bug_report_rounded, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  detection.pestName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'Detail Deteksi',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withOpacity(0.2),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildDetailImage(Uint8List cachedImage) {
    return Flexible(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Container(
          constraints: const BoxConstraints(maxHeight: 300),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.memory(
              cachedImage,
              fit: BoxFit.cover,
              width: double.infinity,
            ),
          ),
        ),
      ),
    );
  }

  static Widget _buildDetailInfo(PestDetection detection) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        children: [
          _buildInfoRow('Nama Hama', detection.pestName, Icons.bug_report),
          const Divider(height: 20),
          _buildInfoRow('ID', '#${detection.id}', Icons.tag),
          const Divider(height: 20),
          _buildInfoRow('Waktu', detection.timestamp, Icons.access_time),
          const Divider(height: 20),
          _buildInfoRow('Confidence', '${detection.confidence}%', Icons.analytics),
        ],
      ),
    );
  }

  static Widget _buildInfoRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.green[50],
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: Colors.green[700]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static void showIpDialog(
    BuildContext context,
    String currentApiUrl,
    Function(String) onSave,
    Function(String) showError,
    Function(String) showSuccess,
  ) {
    final controller = TextEditingController(text: currentApiUrl);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.green[100],
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.router, color: Colors.green[700]),
            ),
            const SizedBox(width: 12),
            const Text('Pengaturan API'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Masukkan IP komputer yang menjalankan Flask API',
              style: TextStyle(fontSize: 13, color: Colors.grey[600]),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                labelText: 'API URL',
                hintText: 'http://192.168.1.100:5000',
                prefixIcon: const Icon(Icons.wifi),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                helperText: 'Format: http://IP:PORT',
              ),
            ),
            const SizedBox(height: 12),
            _buildIpDialogTips(),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              final newUrl = controller.text.trim();
              if (newUrl.isEmpty) {
                showError('URL tidak boleh kosong');
                return;
              }
              if (!newUrl.startsWith('http://') && !newUrl.startsWith('https://')) {
                showError('URL harus dimulai dengan http:// atau https://');
                return;
              }
              onSave(newUrl);
              Navigator.pop(context);
              showSuccess('API URL berhasil diperbarui');
            },
            icon: const Icon(Icons.save),
            label: const Text('Simpan'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildIpDialogTips() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.blue[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: Colors.blue[700]),
              const SizedBox(width: 8),
              Text(
                'Tips:',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.blue[900],
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '• Pastikan HP dan laptop di jaringan WiFi yang sama\n'
            '• Gunakan IP laptop Anda (cek dengan ipconfig)\n'
            '• Port default: 5000',
            style: TextStyle(fontSize: 11, color: Colors.blue[800]),
          ),
        ],
      ),
    );
  }
}