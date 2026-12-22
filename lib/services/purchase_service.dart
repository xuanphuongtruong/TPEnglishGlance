import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';

/// Mua một lần để bỏ quảng cáo (non-consumable).
class PurchaseService {
  PurchaseService._();
  static final instance = PurchaseService._();

  final premium = ValueNotifier<bool>(false);
  final product = ValueNotifier<ProductDetails?>(null);
  StreamSubscription<List<PurchaseDetails>>? _sub;

  Future<void> loadCached() async {
    final p = await SharedPreferences.getInstance();
    premium.value = p.getBool('premium') ?? false;
  }

  Future<void> init() async {
    // Nghe trước khi hỏi giá để không bỏ sót giao dịch còn treo.
    _sub ??= InAppPurchase.instance.purchaseStream
        .listen(handle, onError: (e) => debugPrint('IAP: $e'));
    await loadProduct();
  }

  /// Dịch vụ thanh toán có thể không bao giờ trả lời (máy không có tài khoản cửa hàng).
  Future<bool> _available() => InAppPurchase.instance
      .isAvailable()
      .timeout(const Duration(seconds: 8), onTimeout: () => false);

  Future<bool> loadProduct() async {
    if (product.value != null) return true;
    try {
      if (!await _available()) return false;
      final r = await InAppPurchase.instance
          .queryProductDetails({AppConfig.removeAdsProductId}).timeout(const Duration(seconds: 8));
      if (r.productDetails.isNotEmpty) product.value = r.productDetails.first;
    } catch (e) {
      debugPrint('IAP: $e');
    }
    return product.value != null;
  }

  /// false: cửa hàng chưa sẵn sàng hoặc sản phẩm chưa được tạo.
  Future<bool> buy() async {
    if (!await loadProduct()) return false;
    try {
      return await InAppPurchase.instance
          .buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product.value!));
    } catch (e) {
      debugPrint('IAP: $e');
      return false;
    }
  }

  Future<bool> restore() async {
    try {
      if (!await _available()) return false;
      await InAppPurchase.instance.restorePurchases();
      return true;
    } catch (e) {
      debugPrint('IAP: $e');
      return false;
    }
  }

  @visibleForTesting
  Future<void> handle(List<PurchaseDetails> list) async {
    for (final p in list) {
      final paid = p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored;
      if (paid && p.productID == AppConfig.removeAdsProductId) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('premium', true);
        premium.value = true;
      }
      if (p.pendingCompletePurchase) await InAppPurchase.instance.completePurchase(p);
    }
  }
}
