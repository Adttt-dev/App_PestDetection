import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/pest_detection.dart';

class ApiService {
  String apiUrl;

  ApiService(this.apiUrl);

  void updateApiUrl(String newUrl) {
    apiUrl = newUrl;
  }

  Future<List<PestDetection>> getHistory({int limit = 50}) async {
    try {
      final response = await http.get(
        Uri.parse('$apiUrl/api/history?limit=$limit'),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((item) => PestDetection.fromJson(item)).toList();
      } else {
        throw Exception('Failed to load history: ${response.statusCode}');
      }
    } on TimeoutException {
      throw Exception('Connection timeout');
    } catch (e) {
      throw Exception('Error loading history: $e');
    }
  }

  Future<Map<String, dynamic>> getCurrentData() async {
    try {
      final response = await http.get(
        Uri.parse('$apiUrl/data'),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        throw Exception('Failed to get current data: ${response.statusCode}');
      }
    } on TimeoutException {
      throw Exception('Connection timeout');
    } catch (e) {
      throw Exception('Error getting current data: $e');
    }
  }

  Future<bool> sendCommand(String command, dynamic value) async {
    try {
      final response = await http.post(
        Uri.parse('$apiUrl/control'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({command: value}),
      ).timeout(const Duration(seconds: 5));

      return response.statusCode == 200;
    } on TimeoutException {
      throw Exception('Connection timeout');
    } catch (e) {
      throw Exception('Error sending command: $e');
    }
  }
}