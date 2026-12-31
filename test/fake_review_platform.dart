import 'package:in_app_review_platform_interface/in_app_review_platform_interface.dart';

/// Stands in for the native in-app review plugin.
class FakeReviewPlatform extends InAppReviewPlatform {
  int requests = 0;
  int storeOpens = 0;
  Object? storeError;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<void> requestReview() async => requests++;

  @override
  Future<void> openStoreListing({
    String? appStoreId,
    String? microsoftStoreId,
  }) async {
    final error = storeError;
    if (error != null) throw error;
    storeOpens++;
  }
}
