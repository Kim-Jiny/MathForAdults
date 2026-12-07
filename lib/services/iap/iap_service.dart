import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

/// 검증 토큰(JWT)이 만료됐거나 무효함(401) — 네트워크/서버 오류와 달리 **같은 토큰으로
/// 재시도해봐야 절대 성공하지 않는다**. 호출부가 이걸 구분해서 영구 저장된 귀속 토큰을
/// 정리하고, 다음 시도부턴 최신 로그인 토큰을 쓰게 한다.
class IapVerifyAuthError implements Exception {
  const IapVerifyAuthError();
}

/// 힌트쿠폰 소비 요청 시 서버 잔액이 이미 0임(다른 기기에서 먼저 썼거나 동시 요청 등).
/// 호출부가 로컬 표시값을 서버 진실값으로 재동기화하는 계기로 쓴다.
class InsufficientHintCouponsError implements Exception {
  const InsufficientHintCouponsError();
}

/// 서버 `/iap/verify` 응답.
class IapVerifyResult {
  final bool verified;
  final String? kind; // remove_ads | hint_coupons
  final int coupons;

  /// kind가 hint_coupons일 때만 채워짐 — 서버 계정의 최종 잔액(증분이 아니라 절대값).
  final int? balance;

  /// 서버가 기록한 거래 번호(환불 여부 조회에 쓰는 키). 영수증 JWS 기준이라 서버 DB와 항상 일치.
  final String? transactionId;

  const IapVerifyResult({
    required this.verified,
    this.kind,
    this.coupons = 0,
    this.balance,
    this.transactionId,
  });

  factory IapVerifyResult.fromJson(Map<String, dynamic> j) => IapVerifyResult(
    verified: j['verified'] == true,
    kind: j['kind'] as String?,
    coupons: (j['coupons'] as num?)?.toInt() ?? 0,
    balance: (j['balance'] as num?)?.toInt(),
    transactionId: j['transactionId'] as String?,
  );
}

/// 서버 `/entitlements` 응답 — 계정 기준 영구 엔타이틀먼트(광고 제거)와 힌트쿠폰 잔액.
class IapEntitlements {
  final bool adsRemoved;
  final int hintCoupons;

  const IapEntitlements({required this.adsRemoved, required this.hintCoupons});
}

/// 서버 `/hint-coupons/checkin` 응답.
class CheckInResult {
  final bool granted; // false면 오늘 이미 받음(다른 기기 포함)
  final int balance;

  const CheckInResult({required this.granted, required this.balance});
}

/// 인앱결제 — 상품 조회/구매 요청/영수증 서버 검증. 순수 스토어·네트워크 I/O만 담당하고
/// 구매 성공 시 앱 상태(힌트쿠폰/광고제거)에 반영하는 오케스트레이션은 [IapNotifier]가 한다.
class IapService {
  static const _base = 'https://duo.jiny.shop/api/mathforadults';

  // 서버 mfaIap.ts의 MFA_PRODUCTS와 반드시 일치해야 함.
  static const kRemoveAdsId = 'remove_ads';
  static const kHintCoupons10Id = 'hint_coupons_10';
  static const productIds = {kRemoveAdsId, kHintCoupons10Id};

  Stream<List<PurchaseDetails>> get purchaseStream =>
      InAppPurchase.instance.purchaseStream;

  Future<bool> isAvailable() => InAppPurchase.instance.isAvailable();

  Future<ProductDetails?> queryProduct(String productId) async {
    final res = await InAppPurchase.instance.queryProductDetails({productId});
    if (res.productDetails.isEmpty) return null;
    return res.productDetails.first;
  }

  /// 상점 UI에 실제 스토어 가격(통화·현지화 포함)을 표시하기 위한 일괄 조회.
  /// 콘솔에 상품이 아직 없으면 빈 맵을 돌려준다(호출부가 하드코딩 폴백 문구로 대체).
  Future<Map<String, ProductDetails>> queryProducts(Set<String> ids) async {
    final res = await InAppPurchase.instance.queryProductDetails(ids);
    return {for (final d in res.productDetails) d.id: d};
  }

  /// [accountUuid]가 있으면 구매 요청 자체에 계정 식별자를 심는다(Android는
  /// obfuscatedAccountId, iOS는 appAccountToken으로 매핑됨 — 둘 다 스토어가 서명한
  /// 영수증에 그대로 남아서, 서버가 검증 시 "이 영수증은 원래 어느 계정 건지"를
  /// JWT와 무관하게 직접 확인할 수 있다).
  Future<bool> buyConsumable(ProductDetails details, {String? accountUuid}) =>
      InAppPurchase.instance.buyConsumable(
        purchaseParam: PurchaseParam(
          productDetails: details,
          applicationUserName: accountUuid,
        ),
        // Android 기본값(true)은 구매 즉시 서버 검증과 무관하게 자동으로 소비 처리해버려서,
        // 검증 실패/네트워크 오류 시 결제는 되고 지급은 안 되는데 재시도 경로도 없는
        // 사고로 이어질 수 있다. 우리가 검증에 성공한 뒤에만 [consumeAndroidPurchase]로
        // 직접 소비 처리한다(iOS는 이 개념이 없어 completePurchase만으로 충분하고,
        // StoreKit 플러그인이 항상 autoConsume:true를 요구하므로 Android에서만 false).
        autoConsume: !Platform.isAndroid,
      );

  Future<bool> buyNonConsumable(
    ProductDetails details, {
    String? accountUuid,
  }) => InAppPurchase.instance.buyNonConsumable(
    purchaseParam: PurchaseParam(
      productDetails: details,
      applicationUserName: accountUuid,
    ),
  );

  Future<void> completePurchase(PurchaseDetails p) =>
      InAppPurchase.instance.completePurchase(p);

  /// Android 소모성 상품 전용 — consume은 확인(acknowledge)도 겸하므로 completePurchase
  /// 대신 이걸 호출해야 한다(안 그러면 사용자가 같은 상품을 다시 살 수 없게 막힘).
  /// 서버 검증이 성공해서 실제로 지급을 마친 뒤에만 호출할 것.
  ///
  /// `consumePurchase()`는 실패를 예외가 아니라 `BillingResultWrapper.responseCode`로
  /// 돌려준다 — 결과를 안 보면 실제론 안 끝난(unconsumed) 거래를 끝난 걸로 착각하게 된다.
  /// (지급 자체는 이미 서버 검증 시 확정됐으므로 여기서 실패해도 되돌릴 건 없지만,
  /// 실패를 던져서 로그로 남겨야 다음 구매 시도에서 "이미 소유한 상품" 에러가 떴을 때
  /// 원인을 바로 알 수 있다 — 어차피 미소비 거래는 다음 purchaseStream에서 재시도된다.)
  Future<void> consumeAndroidPurchase(PurchaseDetails p) async {
    final addition = InAppPurchase.instance
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    final result = await addition.consumePurchase(p);
    if (result.responseCode != BillingResponse.ok) {
      throw Exception(
        'Android consume 실패: ${result.responseCode} ${result.debugMessage ?? ''}',
      );
    }
  }

  Future<void> restore() => InAppPurchase.instance.restorePurchases();

  /// 구매 영수증을 서버로 보내 검증. 플랫폼별로 필요한 값이 다르다
  /// (iOS: JWS 하나, Android: originalJson+signature 둘 다 필요 — 일반
  /// `verificationData.serverVerificationData`엔 signature가 없어서 Android는
  /// `GooglePlayPurchaseDetails.billingClientPurchase`에서 따로 꺼내야 한다).
  ///
  /// 네트워크 오류·서버 오류(비2xx)는 예외로 던진다(호출부가 "서버가 확정 응답을
  /// 못 줬다"와 "서버가 검증 결과를 줬다(verified true/false)"를 구분해서, 전자일 땐
  /// 스토어 트랜잭션을 completePurchase 하지 않고 다음 실행 때 재시도하게 하기 위함 —
  /// 안 그러면 결제는 되고 지급은 안 되는 사고가 날 수 있다).
  ///
  /// [token]이 null이면(iOS 게스트 구매) Authorization 헤더 없이 보낸다 — 서버가
  /// 로그인 없는 요청도 영수증 검증 자체는 해주고 계정 잔액만 안 건드린다(App Store
  /// Review Guideline 5.1.1(v): 계정과 무관한 상품 구매에 로그인을 강제할 수 없음).
  Future<IapVerifyResult> verify(String? token, PurchaseDetails p) async {
    final Map<String, dynamic> body;
    if (Platform.isIOS) {
      body = {
        'platform': 'ios',
        'productId': p.productID,
        'transactionId': p.purchaseID ?? '',
        'payload': p.verificationData.serverVerificationData,
      };
    } else {
      final gp = p as GooglePlayPurchaseDetails;
      final purchase = gp.billingClientPurchase;
      body = {
        'platform': 'android',
        'productId': p.productID,
        'transactionId': purchase.orderId,
        'payload': purchase.originalJson,
        'signature': purchase.signature,
      };
    }
    final res = await http
        .post(
          Uri.parse('$_base/iap/verify'),
          headers: {
            'Content-Type': 'application/json',
            if (token != null) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode == 401) {
      throw const IapVerifyAuthError();
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('영수증 검증 요청 실패 (${res.statusCode})');
    }
    return IapVerifyResult.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
  }

  /// 로그인 없이(게스트) 구매한 거래들의 환불 여부 조회. 환불된 거래 번호만 돌려준다.
  /// 실패(네트워크/서버 오류)는 예외 — 호출부가 "환불 안 됨"과 구분해 아무것도 바꾸지 않게 한다.
  Future<Set<String>> fetchRefundedTransactions(List<String> ids) async {
    final res = await http
        .post(
          Uri.parse('$_base/iap/refund-status'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'platform': 'ios', 'transactionIds': ids}),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('환불 상태 조회 실패 (${res.statusCode})');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return {for (final e in (data['refunded'] as List? ?? [])) e as String};
  }

  /// 네트워크/서버 오류(비2xx)는 예외로 던진다 — 호출부([IapNotifier._refreshEntitlements])가
  /// 이걸 "진짜 잔액이 0/광고 안 지워짐"과 구분해서 상태를 섣불리 덮어쓰지 않게 하기 위함.
  /// (예전엔 실패 시 가짜 기본값을 그대로 돌려줘서, 로그인 직후 일시적 5xx 한 번에 화면상
  /// 힌트쿠폰 잔액이 0으로 보이는 버그가 있었음 — 실제 서버 잔액은 멀쩡한데도.)
  Future<IapEntitlements> fetchEntitlements(String token) async {
    final res = await http
        .get(
          Uri.parse('$_base/entitlements'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode == 401) throw const IapVerifyAuthError();
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('엔타이틀먼트 조회 실패 (${res.statusCode})');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return IapEntitlements(
      adsRemoved: data['adsRemoved'] == true,
      hintCoupons: (data['hintCoupons'] as num?)?.toInt() ?? 0,
    );
  }

  /// 계정당 하루 1회 출석 쿠폰 지급 요청. 실제 "하루 한 번"인지 판단은 전부
  /// 서버(mfa_checkins PK 충돌)가 맡는다 — 두 기기에서 각각 호출해도 한 번만 지급됨.
  Future<CheckInResult> claimDailyCheckIn(String token) async {
    final res = await http
        .post(
          Uri.parse('$_base/hint-coupons/checkin'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode == 401) throw const IapVerifyAuthError();
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('출석 쿠폰 요청 실패 (${res.statusCode})');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return CheckInResult(
      granted: data['granted'] == true,
      balance: (data['balance'] as num?)?.toInt() ?? 0,
    );
  }

  /// 힌트쿠폰 1개 원자적 소비. 잔액 부족(409)이면 [InsufficientHintCouponsError].
  Future<int> spendHintCoupon(String token) async {
    final res = await http
        .post(
          Uri.parse('$_base/hint-coupons/spend'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode == 401) throw const IapVerifyAuthError();
    if (res.statusCode == 409) throw const InsufficientHintCouponsError();
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('힌트쿠폰 사용 요청 실패 (${res.statusCode})');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return (data['balance'] as num?)?.toInt() ?? 0;
  }
}

final iapServiceProvider = Provider<IapService>((_) => IapService());
