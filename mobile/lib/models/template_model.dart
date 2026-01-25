import 'package:flutter/foundation.dart';

enum TemplateType {
  calendar,
  collage,
}

enum SlotShape {
  rect,
  circle,
}

class Template {
  final String id;
  final String name;
  final TemplateType type;
  final String pageSize; // 'A4', 'A3', etc.
  final int dpi;
  final String backgroundAsset;
  final List<TemplateSlot> slots;
  final List<TemplateText> texts;
  final int? month;
  final int? year;

  Template({
    required this.id,
    required this.name,
    required this.type,
    required this.pageSize,
    required this.dpi,
    required this.backgroundAsset,
    required this.slots,
    this.texts = const [],
    this.month,
    this.year,
  });
}

class TemplateSlot {
  final String id;
  final double x;
  final double y;
  final double width;
  final double height;
  final SlotShape shape;

  TemplateSlot({
    required this.id,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.shape = SlotShape.rect,
  });
}

class TemplateText {
  final String id;
  final double x;
  final double y;
  final double fontSize;
  final String font; // 'PlayfairDisplay', etc.
  final String align; // 'left', 'center', 'right'
  final String defaultValue;
  final int color; // Hex integer

  TemplateText({
    required this.id,
    required this.x,
    required this.y,
    required this.fontSize,
    this.font = 'Roboto',
    this.align = 'left',
    required this.defaultValue,
    this.color = 0xFF000000,
  });
}

class CropData {
  final double scale;
  final double dx;
  final double dy;

  CropData({
    this.scale = 1.0,
    this.dx = 0.0,
    this.dy = 0.0,
  });
}
