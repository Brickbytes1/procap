import 'package:flutter/material.dart';

enum PropertyKind {
  cottage,
  villa,
  apartment,
  skyscraper,
  townhouses,
  mansion,
  beachHouse,
  office,
}

enum SceneTime { day, sunset, night }

/// A real-estate listing the player "restores" by solving the puzzle.
class Property {
  final int id;
  final String name;
  final String city;
  final PropertyKind kind;
  final SceneTime time;
  final Color wall;
  final Color roof;
  final Color accent;
  final int price;

  const Property(
    this.id,
    this.name,
    this.city,
    this.kind,
    this.time,
    this.wall,
    this.roof,
    this.accent,
    this.price,
  );

  String get typeLabel {
    switch (kind) {
      case PropertyKind.cottage:
        return 'Cottage';
      case PropertyKind.villa:
        return 'Modern Villa';
      case PropertyKind.apartment:
        return 'Apartment Block';
      case PropertyKind.skyscraper:
        return 'Skyscraper';
      case PropertyKind.townhouses:
        return 'Townhouses';
      case PropertyKind.mansion:
        return 'Mansion';
      case PropertyKind.beachHouse:
        return 'Beach House';
      case PropertyKind.office:
        return 'Office Park';
    }
  }

  static const List<Property> all = [
    Property(0, 'Maple Cottage', 'Portland', PropertyKind.cottage,
        SceneTime.day, Color(0xFFFFF0D4), Color(0xFFB8503A), Color(0xFF3D7CC9), 240000),
    Property(1, 'Skyview Apartments', 'Chicago', PropertyKind.apartment,
        SceneTime.day, Color(0xFFE8D5B7), Color(0xFF6B4F3A), Color(0xFF2EC4B6), 520000),
    Property(2, 'Glass Villa', 'Malibu', PropertyKind.villa, SceneTime.day,
        Color(0xFFF2F2F2), Color(0xFF2B2F3A), Color(0xFFB07A4F), 1850000),
    Property(3, 'Harbor Tower', 'New York', PropertyKind.skyscraper,
        SceneTime.sunset, Color(0xFF5C7EA6), Color(0xFF1F2A44), Color(0xFFFFC94D), 4200000),
    Property(4, 'Rowhouse Lane', 'Boston', PropertyKind.townhouses,
        SceneTime.day, Color(0xFFD98C6A), Color(0xFF4A3B47), Color(0xFF6BA368), 680000),
    Property(5, 'Oakwood Manor', 'Surrey', PropertyKind.mansion,
        SceneTime.sunset, Color(0xFFF3E3C3), Color(0xFF5A4A6A), Color(0xFFC94C4C), 3100000),
    Property(6, 'Coral Beach House', 'Miami', PropertyKind.beachHouse,
        SceneTime.day, Color(0xFFFFFFFF), Color(0xFF1FA2B8), Color(0xFFFF7F6B), 1250000),
    Property(7, 'Nova Business Park', 'Austin', PropertyKind.office,
        SceneTime.day, Color(0xFF8FB3D9), Color(0xFF2D3E55), Color(0xFFFF9F43), 2900000),
    Property(8, 'Rosewood Cottage', 'Cotswolds', PropertyKind.cottage,
        SceneTime.sunset, Color(0xFFF7D9C4), Color(0xFF7A3E4D), Color(0xFF5B8E7D), 310000),
    Property(9, 'Lumen Lofts', 'Berlin', PropertyKind.apartment,
        SceneTime.night, Color(0xFFB7A99A), Color(0xFF3C3C54), Color(0xFFFFD166), 760000),
    Property(10, 'Cliffside Villa', 'Santorini', PropertyKind.villa,
        SceneTime.sunset, Color(0xFFFFFFFF), Color(0xFF2E5EAA), Color(0xFF2E5EAA), 2400000),
    Property(11, 'Apex Tower', 'Dubai', PropertyKind.skyscraper,
        SceneTime.night, Color(0xFF4B6584), Color(0xFF1B1F3B), Color(0xFF7EE8FA), 9800000),
    Property(12, 'Painted Ladies', 'San Francisco', PropertyKind.townhouses,
        SceneTime.sunset, Color(0xFF8EC5C0), Color(0xFF5B3A5E), Color(0xFFE9B44C), 1950000),
    Property(13, 'Windsor Estate', 'Cheshire', PropertyKind.mansion,
        SceneTime.day, Color(0xFFE8DCC8), Color(0xFF3F4E4F), Color(0xFF8B2E2E), 5600000),
    Property(14, 'Sunset Bungalow', 'Bali', PropertyKind.beachHouse,
        SceneTime.sunset, Color(0xFFF4E0C0), Color(0xFF8C5A3C), Color(0xFF2A9D8F), 890000),
    Property(15, 'Zenith Plaza', 'Singapore', PropertyKind.office,
        SceneTime.night, Color(0xFF6F8FAF), Color(0xFF1D2B3F), Color(0xFF4ADE80), 7400000),
  ];

  static Property forLevel(int level) => all[(level - 1) % all.length];
}

String formatMoney(num v) {
  if (v >= 1000000) {
    final m = v / 1000000;
    return '\$${m.toStringAsFixed(m >= 10 || m == m.roundToDouble() ? 0 : 2)}M';
  }
  if (v >= 1000) {
    final k = v / 1000;
    return '\$${k.toStringAsFixed(k == k.roundToDouble() ? 0 : 1)}K';
  }
  return '\$${v.toInt()}';
}
