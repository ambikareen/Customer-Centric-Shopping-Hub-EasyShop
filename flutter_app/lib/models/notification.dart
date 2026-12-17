// lib/models/notification.dart
class NotificationModel {
  final int notificationId;
  final String message;
  final String productName;
  final String shopName;
  final String date;

  NotificationModel({
    required this.notificationId,
    required this.message,
    required this.productName,
    required this.shopName,
    required this.date,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      notificationId: json['notification_id'],
      message: json['message'],
      productName: json['product_name'],
      shopName: json['shop_name'],
      date: json['date'],
    );
  }
}