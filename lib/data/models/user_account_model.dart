import 'package:cloud_firestore/cloud_firestore.dart';

import '../../shared/models/user_role.dart';

/// A thin view over a `users/{uid}` doc — the one place `isActive` lives,
/// since staff have no dedicated model class and trainers/staff/admin all
/// share this collection. Used by the admin's Trainer & Staff Management
/// screen; students read their own `users` doc fields directly through
/// [AuthService.getUserProfile] instead of this model.
class UserAccountModel {
  const UserAccountModel({
    required this.uid,
    required this.email,
    required this.fullName,
    required this.phone,
    required this.role,
    this.isActive = true,
    this.createdAt,
  });

  final String uid;
  final String email;
  final String fullName;
  final String phone;
  final UserRole role;

  /// Missing on older seeded docs (predating this field) — always treated
  /// as active in that case, see [fromFirestore], so nothing needs a
  /// migration.
  final bool isActive;

  final DateTime? createdAt;

  factory UserAccountModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return UserAccountModel(
      uid: doc.id,
      email: data['email'] as String? ?? '',
      fullName: data['fullName'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      role: UserRole.fromString(data['role'] as String? ?? ''),
      isActive: data['isActive'] as bool? ?? true,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'email': email,
      'fullName': fullName,
      'phone': phone,
      'role': role.name,
      'isActive': isActive,
      'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
    };
  }

  UserAccountModel copyWith({String? fullName, String? phone, bool? isActive}) {
    return UserAccountModel(
      uid: uid,
      email: email,
      role: role,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
    );
  }
}
