class PestDetection {
  final int id;
  final String timestamp;
  final String imageBase64;
  final bool motionDetected;
  final int confidence;
  final String pestName;

  PestDetection({
    required this.id,
    required this.timestamp,
    required this.imageBase64,
    required this.motionDetected,
    required this.confidence,
    required this.pestName,
  });

  factory PestDetection.fromJson(Map<String, dynamic> json) {
    return PestDetection(
      id: json['id'] ?? 0,
      timestamp: json['timestamp']?.toString() ?? '',
      imageBase64: json['image']?.toString() ?? '',
      motionDetected: json['motionDetected'] ?? false,
      confidence: json['confidence'] ?? 0,
      pestName: json['pestName']?.toString() ?? json['pest_name']?.toString() ?? 'Unknown Pest',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'timestamp': timestamp,
      'image': imageBase64,
      'motionDetected': motionDetected,
      'confidence': confidence,
      'pestName': pestName,
    };
  }
}