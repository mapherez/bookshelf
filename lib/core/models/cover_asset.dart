class CoverAsset {
  const CoverAsset({
    required this.id,
    required this.mimeType,
    required this.fileExtension,
    required this.byteLength,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String mimeType;
  final String fileExtension;
  final int byteLength;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory CoverAsset.fromJson(Map<String, dynamic> json) {
    return CoverAsset(
      id: json['id'] as String,
      mimeType: json['mimeType'] as String,
      fileExtension: json['fileExtension'] as String,
      byteLength: (json['byteLength'] as num).toInt(),
      createdAt:
          DateTime.parse(json['createdAt'] as String).toUtc(),
      updatedAt:
          DateTime.parse(json['updatedAt'] as String).toUtc(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'mimeType': mimeType,
      'fileExtension': fileExtension,
      'byteLength': byteLength,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  CoverAsset copyWith({
    String? id,
    String? mimeType,
    String? fileExtension,
    int? byteLength,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CoverAsset(
      id: id ?? this.id,
      mimeType: mimeType ?? this.mimeType,
      fileExtension: fileExtension ?? this.fileExtension,
      byteLength: byteLength ?? this.byteLength,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
