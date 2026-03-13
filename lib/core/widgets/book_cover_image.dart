import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/cover_storage_service.dart';

class BookCoverImage extends StatelessWidget {
  const BookCoverImage({
    super.key,
    required this.coverStorageService,
    required this.title,
    required this.width,
    required this.height,
    required this.borderRadius,
    this.coverAssetId,
    this.textStyle,
  });

  final CoverStorageService coverStorageService;
  final String title;
  final String? coverAssetId;
  final double width;
  final double height;
  final double borderRadius;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    if (coverAssetId == null || coverAssetId!.isEmpty) {
      return _CoverFallback(
        title: title,
        width: width,
        height: height,
        borderRadius: borderRadius,
        textStyle: textStyle,
      );
    }

    return FutureBuilder<Uint8List?>(
      future: coverStorageService.readCoverBytes(coverAssetId!),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) {
          return _CoverFallback(
            title: title,
            width: width,
            height: height,
            borderRadius: borderRadius,
            textStyle: textStyle,
          );
        }

        return ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: Image.memory(
            bytes,
            width: width,
            height: height,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
        );
      },
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback({
    required this.title,
    required this.width,
    required this.height,
    required this.borderRadius,
    this.textStyle,
  });

  final String title;
  final double width;
  final double height;
  final double borderRadius;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.brown.shade200,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      alignment: Alignment.center,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Text(
          _initials(title),
          style: textStyle ??
              Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

String _initials(String title) {
  final parts = title.trim().split(RegExp(r'\s+'));
  return parts.take(2).map((part) => part[0]).join().toUpperCase();
}
